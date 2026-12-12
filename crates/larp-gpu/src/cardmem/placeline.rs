//! Revisit large read-only shadows that fell back to system memory
//! under the VRAM placement line or the shadow pools' caps.

use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::sync::{Arc, Mutex, OnceLock, Weak};

use crate::askwhy::Who;
use crate::shadow::Shadow;

const PER_FRAME_DEFAULT: u64 = 64 << 20;
const PER_FRAME_TIGHT: u64 = 16 << 20;
const UNTRACKED: u64 = 0;
const SPILLED: u64 = 1;
const INELIGIBLE: u64 = u64::MAX;

fn per_frame_budget(tight_budget: bool, override_mb: Option<&str>) -> u64 {
    if let Some(raw) = override_mb
        && let Ok(mb) = raw.trim().parse::<u64>()
        && (4..=256).contains(&mb)
    {
        return mb << 20;
    }
    if tight_budget { PER_FRAME_TIGHT } else { PER_FRAME_DEFAULT }
}

fn per_frame() -> u64 {
    static BUDGET: OnceLock<u64> = OnceLock::new();
    let override_mb = std::env::var("LARP_PLACE_MOVE_MB").ok();
    *BUDGET.get_or_init(|| per_frame_budget(super::tight_budget(), override_mb.as_deref()))
}

pub(crate) fn enabled() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| crate::enabled_by_default("LARP_PLACE_MOVE"))
}

pub(crate) struct Mark(AtomicU64);

impl Mark {
    pub(crate) const fn new() -> Self {
        Self(AtomicU64::new(UNTRACKED))
    }

    pub(crate) fn spilled(&mut self) {
        if enabled() {
            *self.0.get_mut() = SPILLED;
        }
    }

    pub(crate) fn asked(&self, who: Who) {
        let state = self.0.load(Relaxed);
        if state == UNTRACKED || state == INELIGIBLE
            || matches!(who, Who::CopySource | Who::CopyDest | Who::Fill | Who::RtRange)
        {
            return;
        }
        let now = crate::frame::current() + 2;
        if state < now {
            // A recording thread may declare a write while another is
            // recording a read. INELIGIBLE must remain terminal.
            self.0.fetch_max(now, Relaxed);
        }
    }

    pub(crate) fn wrote(&self) {
        if self.0.load(Relaxed) != UNTRACKED {
            self.0.store(INELIGIBLE, Relaxed);
        }
    }

    pub(crate) fn promoted(&self) {
        self.0.store(INELIGIBLE, Relaxed);
    }

    fn eligible(&self) -> bool {
        !matches!(self.0.load(Relaxed), UNTRACKED | INELIGIBLE)
    }

    pub(crate) fn recent(&self, frame: u64) -> bool {
        let state = self.0.load(Relaxed);
        state > SPILLED && state != INELIGIBLE && state >= frame + 1
    }
}

static SPILLS: Mutex<Vec<Weak<Shadow>>> = Mutex::new(Vec::new());

/// Called after a shadow is stored, with neither shadow table locked.
pub(crate) fn note(copy: &Arc<Shadow>) {
    // A recording thread may already have bound the copy after the table
    // was unlocked. Its frame stamp still identifies an eligible spill.
    if copy.place.eligible() {
        SPILLS.lock().unwrap_or_else(|e| e.into_inner()).push(Arc::downgrade(copy));
    }
}

/// Called under the submission lock before planning any new flight.
pub(crate) fn mover() {
    if !enabled() {
        return;
    }
    static LAST: AtomicU64 = AtomicU64::new(u64::MAX);
    let frame = crate::frame::current();
    if LAST.swap(frame, Relaxed) == frame {
        return;
    }

    let candidates: Vec<_> = {
        let mut spills = SPILLS.lock().unwrap_or_else(|e| e.into_inner());
        let mut candidates = Vec::new();
        spills.retain(|weak| {
            let Some(copy) = weak.upgrade() else { return false };
            if copy.place.recent(frame) {
                candidates.push(copy);
                true
            } else {
                copy.place.eligible()
            }
        });
        candidates
    };
    if candidates.is_empty() {
        return;
    }

    let mut room = super::placement_room().min(per_frame());
    let mut moved = 0;
    for copy in candidates {
        if room == 0 {
            break;
        }
        let (start, len) = copy.span();
        let bytes = len.next_multiple_of(1 << 16);
        if bytes > room
            || crate::host::flights_write(start as usize, (start + len) as usize)
            || copy.writes_pending()
        {
            continue;
        }
        if crate::shadow::place_move(&copy, bytes, frame) {
            room -= bytes;
            moved += bytes;
        }
    }
    if moved != 0 {
        tracing::debug!(frame, mib = (moved as f64) / ((1 << 20) as f64), "card memory: promoted read-only shadows");
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_recent_read_only_bindings_are_candidates() {
        let frame = crate::frame::current();
        let mark = Mark(AtomicU64::new(SPILLED));
        mark.asked(Who::CopySource);
        assert!(!mark.recent(frame));
        mark.asked(Who::Vertex);
        assert!(mark.eligible());
        assert!(mark.recent(frame));
        assert!(mark.recent(frame + 1));
        assert!(!mark.recent(frame + 2));
        mark.wrote();
        mark.asked(Who::Index);
        assert!(!mark.recent(frame));
        assert!(!mark.eligible());
    }

    #[test]
    fn per_frame_budget_scales_down_on_tight_vram_and_honors_override() {
        assert_eq!(per_frame_budget(true, None), PER_FRAME_TIGHT);
        assert_eq!(per_frame_budget(false, None), PER_FRAME_DEFAULT);
        assert_eq!(per_frame_budget(true, Some("24")), 24 << 20);
        assert_eq!(per_frame_budget(true, Some("1")), PER_FRAME_TIGHT);
    }
}
