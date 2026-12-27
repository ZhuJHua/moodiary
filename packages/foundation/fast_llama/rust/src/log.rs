use std::cell::RefCell;
use std::fmt::{Debug, Write};

use tracing::field::{Field, Visit};
use tracing::span::{Attributes, Id, Record};
use tracing::subscriber::{Interest, with_default};
use tracing::{Event, Level, Metadata, Subscriber};

use crate::api::llama::{LlamaError, LlamaErrorKind};

thread_local! {
    static ERRORS: RefCell<String> = const { RefCell::new(String::new()) };
}

/// Collects the errors llama.cpp logs on this thread: its API reports only that a call failed.
pub fn capture<T>(run: impl FnOnce() -> T) -> T {
    with_default(Errors, run)
}

pub fn clear() {
    ERRORS.with_borrow_mut(String::clear);
}

pub fn failure(operation: &str, fallback: LlamaErrorKind) -> LlamaError {
    let logged = ERRORS.with_borrow(|errors| errors.trim().to_owned());
    LlamaError {
        kind: classify(&logged).unwrap_or(fallback),
        message: format!("{operation}: {logged}"),
    }
}

pub fn out_of_memory() -> bool {
    ERRORS.with_borrow(|errors| classify(errors)) == Some(LlamaErrorKind::OutOfMemory)
}

fn classify(logged: &str) -> Option<LlamaErrorKind> {
    if logged.is_empty() {
        return None;
    }
    let logged = logged.to_lowercase();
    let has = |needles: &[&str]| needles.iter().any(|needle| logged.contains(needle));
    if has(&[
        "out of memory",
        "bad_alloc",
        "cannot allocate",
        "failed to allocate",
        "allocation failed",
        "insufficient memory",
        "outofdevicememory",
        "outofhostmemory",
        "out_of_device_memory",
        "out_of_host_memory",
    ]) {
        Some(LlamaErrorKind::OutOfMemory)
    } else if has(&["unknown model arch"]) {
        Some(LlamaErrorKind::UnsupportedModel)
    } else {
        None
    }
}

struct Errors;

impl Subscriber for Errors {
    fn register_callsite(&self, metadata: &'static Metadata<'static>) -> Interest {
        if self.enabled(metadata) {
            Interest::always()
        } else {
            Interest::never()
        }
    }

    fn enabled(&self, metadata: &Metadata<'_>) -> bool {
        metadata.is_event() && *metadata.level() == Level::ERROR
    }

    fn event(&self, event: &Event<'_>) {
        ERRORS.with_borrow_mut(|errors| event.record(&mut Message(errors)));
    }

    fn new_span(&self, _: &Attributes<'_>) -> Id {
        Id::from_u64(1)
    }

    fn record(&self, _: &Id, _: &Record<'_>) {}
    fn record_follows_from(&self, _: &Id, _: &Id) {}
    fn enter(&self, _: &Id) {}
    fn exit(&self, _: &Id) {}
}

struct Message<'a>(&'a mut String);

impl Visit for Message<'_> {
    fn record_debug(&mut self, field: &Field, value: &dyn Debug) {
        if field.name() == "message" {
            let _ = writeln!(self.0, "{value:?}");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn logged_errors_name_the_cause() {
        capture(|| {
            clear();
            tracing::info!("failed to allocate");
            assert!(!out_of_memory());
            tracing::error!(target: "ggml", "error: Insufficient Memory");
            assert!(out_of_memory());
            let error = failure("Decode", LlamaErrorKind::Native);
            assert_eq!(error.kind, LlamaErrorKind::OutOfMemory);
            assert_eq!(error.message, "Decode: error: Insufficient Memory");
            clear();
            tracing::error!(
                target: "ggml",
                "ggml_vulkan: error ErrorOutOfDeviceMemory at ggml-vulkan.cpp:374"
            );
            assert!(out_of_memory());
            clear();
            tracing::error!("unknown model architecture: 'other'");
            assert_eq!(
                failure("Load", LlamaErrorKind::BadFile).kind,
                LlamaErrorKind::UnsupportedModel
            );
        });
    }
}
