use std::cell::RefCell;
use std::rc::Rc;
use std::sync::{Mutex, PoisonError, mpsc};
use std::thread;

use llama_cpp_2::model::LlamaModel;
use tokio::sync::oneshot;
use tokio_util::sync::CancellationToken;

use crate::api::llama::{LlamaError, LlamaErrorKind};
use crate::log;
use crate::session::{self, Session};

pub type Result<T> = std::result::Result<T, LlamaError>;
type Job = Box<dyn FnOnce(&mut Session<'_>) + Send>;

pub fn error(kind: LlamaErrorKind, message: impl Into<String>) -> LlamaError {
    LlamaError {
        kind,
        message: message.into(),
    }
}

/// Set by the caller of one request or by closing the whole model.
#[derive(Clone)]
pub struct Cancel {
    request: CancellationToken,
    closing: CancellationToken,
}

impl Cancel {
    pub fn is_cancelled(&self) -> bool {
        self.request.is_cancelled() || self.closing.is_cancelled()
    }

    pub fn check(&self) -> Result<()> {
        if self.is_cancelled() {
            return Err(error(LlamaErrorKind::Cancelled, "Request cancelled"));
        }
        Ok(())
    }

    async fn cancelled(&self) {
        tokio::select! {
            () = self.request.cancelled() => {}
            () = self.closing.cancelled() => {}
        }
    }
}

pub struct Worker {
    jobs: Mutex<Option<mpsc::Sender<Job>>>,
    closing: CancellationToken,
    stopped: CancellationToken,
}

impl Worker {
    /// `progress` returns false to stop loading.
    pub async fn open(
        path: String,
        draft_path: Option<String>,
        context_length: u32,
        pending_retrieval: u32,
        cancel: CancellationToken,
        progress: impl FnMut(f32) -> bool + Send + 'static,
    ) -> Result<Worker> {
        let (jobs, queue) = mpsc::channel();
        let (ready, opened) = oneshot::channel();
        let worker = Worker {
            jobs: Mutex::new(Some(jobs)),
            closing: CancellationToken::new(),
            stopped: CancellationToken::new(),
        };
        let cancel = Cancel {
            request: cancel,
            closing: worker.closing.clone(),
        };
        let stopped = worker.stopped.clone().drop_guard();
        thread::Builder::new()
            .name("fast_llama".into())
            .spawn(move || {
                let _stopped = stopped;
                log::capture(|| {
                    let models = load_models(
                        &path,
                        draft_path.as_deref(),
                        context_length,
                        pending_retrieval,
                        &cancel,
                        progress,
                    );
                    serve(models, context_length, &cancel, ready, &queue)
                });
            })
            .map_err(|e| error(LlamaErrorKind::Native, e.to_string()))?;
        opened.await.unwrap_or_else(|_| Err(disposed()))?;
        Ok(worker)
    }

    /// Cancelling returns at once, even while an earlier job runs.
    pub async fn run<T: Send + 'static>(
        &self,
        request: &CancellationToken,
        job: impl FnOnce(&mut Session<'_>, &Cancel) -> Result<T> + Send + 'static,
    ) -> Result<T> {
        let cancel = Cancel {
            request: request.clone(),
            closing: self.closing.clone(),
        };
        let (reply, result) = oneshot::channel();
        let running = cancel.clone();
        self.send(Box::new(move |session| {
            log::clear();
            let _ = reply.send(running.check().and_then(|()| job(session, &running)));
        }))?;
        tokio::select! {
            biased;
            result = result => result.unwrap_or_else(|_| Err(disposed())),
            () = cancel.cancelled() => {
                cancel.check()?;
                Err(disposed())
            }
        }
    }

    fn send(&self, job: Job) -> Result<()> {
        let jobs = self.jobs.lock().unwrap_or_else(PoisonError::into_inner);
        let jobs = jobs.as_ref().ok_or_else(disposed)?;
        jobs.send(job).map_err(|_| disposed())
    }

    pub async fn close(&self) {
        self.stop();
        self.stopped.cancelled().await;
    }

    fn stop(&self) {
        self.closing.cancel();
        self.jobs
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .take();
    }
}

impl Drop for Worker {
    fn drop(&mut self) {
        self.stop();
    }
}

fn disposed() -> LlamaError {
    error(LlamaErrorKind::Disposed, "Model closed")
}

struct LoadedModels {
    model: LlamaModel,
    draft: Option<LlamaModel>,
    moe_cache_bytes: usize,
    use_mtp: bool,
}

fn load_models(
    path: &str,
    draft_path: Option<&str>,
    context_length: u32,
    pending_retrieval: u32,
    cancel: &Cancel,
    progress: impl FnMut(f32) -> bool + 'static,
) -> Result<LoadedModels> {
    cancel.check()?;
    session::check_files(path)?;
    if let Some(draft_path) = draft_path {
        session::check_files(draft_path)?;
    }
    let plan = session::prepare_load(path, draft_path, context_length, pending_retrieval)?;
    let Some(draft_path) = draft_path else {
        return Ok(LoadedModels {
            model: session::load(path, plan.model, cancel, progress)?,
            draft: None,
            moe_cache_bytes: plan.moe_cache_bytes,
            use_mtp: plan.use_mtp,
        });
    };
    let progress = Rc::new(RefCell::new(progress));
    let target_progress = Rc::clone(&progress);
    let model = session::load(path, plan.model, cancel, move |v| {
        (target_progress.borrow_mut())(v * 0.9)
    })?;
    let draft = session::load(draft_path, plan.draft, cancel, move |v| {
        (progress.borrow_mut())(0.9 + v * 0.1)
    })?;
    Ok(LoadedModels {
        model,
        draft: Some(draft),
        moe_cache_bytes: plan.moe_cache_bytes,
        use_mtp: plan.use_mtp,
    })
}

fn serve(
    models: Result<LoadedModels>,
    context_length: u32,
    cancel: &Cancel,
    ready: oneshot::Sender<Result<()>>,
    queue: &mpsc::Receiver<Job>,
) {
    let LoadedModels {
        model,
        draft,
        moe_cache_bytes,
        use_mtp,
    } = match models {
        Ok(models) => models,
        Err(e) => {
            let _ = ready.send(Err(e));
            return;
        }
    };
    let failure = match Session::new(
        &model,
        draft.as_ref(),
        context_length,
        moe_cache_bytes,
        use_mtp,
        cancel,
    ) {
        Ok(mut session) => {
            let _ = ready.send(Ok(()));
            while let Ok(job) = queue.recv() {
                job(&mut session);
            }
            return;
        }
        Err(e) => e,
    };
    // The caller may load another model as soon as it hears of the failure.
    drop(draft);
    drop(model);
    let _ = ready.send(Err(failure));
}
