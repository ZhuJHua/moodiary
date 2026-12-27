use std::io::{self, Read};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

use reqwest::{StatusCode, header};
use sha2::{Digest, Sha256};
use tokio::fs::{self, File};
use tokio::io::{AsyncSeekExt, AsyncWriteExt, BufWriter};
use tokio::time::{Instant, sleep};

use super::request::{HttpClient, HttpError, HttpErrorKind as Kind, RequestOptions};
use super::request::{err, map_reqwest_err, status_error};

const RETRIES: u32 = 3;
const IDLE_TIMEOUT: Duration = Duration::from_secs(60);
const PROGRESS_STEP: u64 = 512 * 1024;
const WRITE_BUF: usize = 1024 * 1024;
const HASH_BUF: usize = 2 * 1024 * 1024;

impl From<io::Error> for HttpError {
    fn from(e: io::Error) -> Self {
        let kind = match e.kind() {
            io::ErrorKind::StorageFull | io::ErrorKind::QuotaExceeded => Kind::DiskFull,
            _ => Kind::Unknown,
        };
        err(kind, e.to_string())
    }
}

fn retryable(error: &HttpError) -> bool {
    matches!(
        error.kind,
        Kind::Timeout | Kind::Connect | Kind::Request | Kind::Decode
    ) || matches!(error.status, Some(408 | 429 | 500 | 502 | 503 | 504))
}

fn check_cancel(cancel: &impl Fn() -> bool) -> Result<(), HttpError> {
    if cancel() {
        return Err(err(Kind::Unknown, "cancelled"));
    }
    Ok(())
}

// CancelToken is a flag, so poll it while the server is silent.
async fn receive<T>(
    future: impl Future<Output = reqwest::Result<T>>,
    cancel: &impl Fn() -> bool,
) -> Result<T, HttpError> {
    tokio::pin!(future);
    let start = Instant::now();
    loop {
        check_cancel(cancel)?;
        tokio::select! {
            value = &mut future => return value.map_err(map_reqwest_err),
            _ = sleep(Duration::from_millis(100)) => {}
        }
        if start.elapsed() >= IDLE_TIMEOUT {
            return Err(err(Kind::Timeout, "no data received"));
        }
    }
}

struct Partial {
    path: String,
    writer: BufWriter<File>,
    received: u64,
    hash: Option<Sha256>,
}

impl Partial {
    async fn open(path: &str, cancel: &impl Fn() -> bool) -> Result<Self, HttpError> {
        check_cancel(cancel)?;
        let mut file = fs::OpenOptions::new()
            .read(true)
            .write(true)
            .create(true)
            .truncate(false)
            .open(path)
            .await?;
        let received = file.seek(io::SeekFrom::End(0)).await?;
        let hash = (received == 0).then(Sha256::new);
        Ok(Self {
            path: path.to_owned(),
            writer: BufWriter::with_capacity(WRITE_BUF, file),
            received,
            hash,
        })
    }

    async fn restart(&mut self) -> io::Result<()> {
        self.writer.flush().await?;
        self.writer.get_mut().set_len(0).await?;
        self.writer.get_mut().rewind().await?;
        self.received = 0;
        self.hash = Some(Sha256::new());
        Ok(())
    }

    async fn digest(&mut self, cancel: &impl Fn() -> bool) -> Result<String, HttpError> {
        if let Some(hash) = self.hash.take() {
            return Ok(format!("{:x}", hash.finalize()));
        }
        check_cancel(cancel)?;
        self.writer.flush().await?;
        let path = self.path.clone();
        let stop = Arc::new(AtomicBool::new(false));
        let stopped = Arc::clone(&stop);
        let mut handle = tokio::task::spawn_blocking(move || -> Result<String, HttpError> {
            let mut file = std::fs::File::open(&path)?;
            let mut hash = Sha256::new();
            let mut buf = vec![0; HASH_BUF];
            loop {
                if stopped.load(Ordering::Relaxed) {
                    return Err(err(Kind::Unknown, "cancelled"));
                }
                let n = file.read(&mut buf)?;
                if n == 0 {
                    return Ok(format!("{:x}", hash.finalize()));
                }
                hash.update(&buf[..n]);
            }
        });
        loop {
            if cancel() {
                stop.store(true, Ordering::Relaxed);
                return Err(err(Kind::Unknown, "cancelled"));
            }
            tokio::select! {
                res = &mut handle => {
                    return res.map_err(|e| err(Kind::Unknown, e.to_string()))?;
                }
                _ = sleep(Duration::from_millis(50)) => {}
            }
        }
    }
}

impl HttpClient {
    async fn fetch(
        &self,
        options: &RequestOptions,
        size: u64,
        part: &mut Partial,
        progress: &impl Fn(i64),
        cancel: &impl Fn() -> bool,
    ) -> Result<(), HttpError> {
        let mut request = self.builder(options)?;
        if part.received > 0 {
            request = request.header(header::RANGE, format!("bytes={}-", part.received));
        }
        let mut response = receive(request.send(), cancel).await?;
        let status = response.status();
        if !status.is_success() {
            return Err(status_error(status));
        }
        if part.received > 0 && status != StatusCode::PARTIAL_CONTENT {
            part.restart().await?;
        }
        let mut reported = part.received;
        while part.received < size
            && let Some(bytes) = receive(response.chunk(), cancel).await?
        {
            part.writer.write_all(&bytes).await?;
            if let Some(hash) = &mut part.hash {
                hash.update(&bytes);
            }
            part.received += bytes.len() as u64;
            if part.received == size || part.received - reported >= PROGRESS_STEP {
                reported = part.received;
                progress(reported as i64);
            }
        }
        Ok(())
    }

    /// Resumes `{dest_path}.part` and publishes `dest_path` once its SHA-256 matches.
    pub async fn download_file(
        &self,
        options: RequestOptions,
        dest_path: String,
        size: i64,
        sha256: String,
        on_progress: impl Fn(i64) + Send + Sync,
        cancelled: impl Fn() -> bool + Send + Sync,
    ) -> Result<(), HttpError> {
        let size = size as u64;
        let path = format!("{dest_path}.part");
        let mut part = Partial::open(&path, &cancelled).await?;
        let mut attempt = 0;
        let mut furthest = part.received;
        while part.received < size {
            let result = self
                .fetch(&options, size, &mut part, &on_progress, &cancelled)
                .await;
            part.writer.flush().await?;
            // A server that ignores Range may keep sending the same prefix.
            if part.received > furthest {
                furthest = part.received;
                attempt = 0;
            }
            match result {
                Ok(()) => break,
                Err(e) if attempt < RETRIES && retryable(&e) => {
                    sleep(Duration::from_millis(250 << attempt)).await;
                    attempt += 1;
                }
                Err(e) => return Err(e),
            }
        }
        if part.digest(&cancelled).await? != sha256 {
            drop(part);
            fs::remove_file(&path).await?;
            return Err(err(Kind::HashMismatch, "SHA-256 mismatch"));
        }
        part.writer.flush().await?;
        part.writer.get_ref().sync_all().await?;
        drop(part);
        fs::rename(&path, &dest_path).await?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::http::request::{ClientSettings, HttpMethod};
    use std::path::{Path, PathBuf};
    use tokio::io::AsyncReadExt;
    use tokio::net::TcpListener;
    use tokio::task::JoinHandle;

    const FULL: &str = "200 OK\r\nContent-Length: 6\r\n\r\nabcdef";
    const PREFIX: &str = "200 OK\r\nContent-Length: 6\r\n\r\nabc";
    const SUFFIX: &str =
        "206 Partial Content\r\nContent-Length: 3\r\nContent-Range: bytes 3-5/6\r\n\r\ndef";
    const FORBIDDEN: &str = "403 Forbidden\r\nContent-Length: 0\r\n\r\n";

    async fn server(responses: &'static [&str]) -> (String, JoinHandle<Vec<String>>) {
        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let url = format!("http://{}", listener.local_addr().unwrap());
        let task = tokio::spawn(async move {
            let mut requests = Vec::new();
            for response in responses {
                let (mut socket, _) = listener.accept().await.unwrap();
                let mut buf = Vec::new();
                while !buf.ends_with(b"\r\n\r\n") {
                    buf.push(socket.read_u8().await.unwrap());
                }
                requests.push(String::from_utf8(buf).unwrap().to_ascii_lowercase());
                socket
                    .write_all(format!("HTTP/1.1 {response}").as_bytes())
                    .await
                    .unwrap();
                socket.shutdown().await.unwrap();
            }
            requests
        });
        (url, task)
    }

    fn target(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("fastcore-{name}-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    async fn download(url: &str, dir: &Path) -> Result<(), HttpError> {
        let settings = ClientSettings {
            base_url: None,
            connect_timeout_ms: None,
            timeout_ms: None,
            user_agent: None,
            max_redirects: None,
            throw_on_status: true,
        };
        let options = RequestOptions {
            method: HttpMethod::Get,
            url: url.into(),
            query: vec![],
            headers: vec![],
            timeout_ms: None,
            throw_on_status: None,
        };
        HttpClient::new(settings)
            .unwrap()
            .download_file(
                options,
                dir.join("model").to_str().unwrap().into(),
                6,
                format!("{:x}", Sha256::digest(b"abcdef")),
                |_| {},
                || false,
            )
            .await
    }

    #[tokio::test]
    async fn truncated_transfers_retry_from_the_partial() {
        let dir = target("resume");
        let (url, requests) = server(&[PREFIX, FORBIDDEN, SUFFIX]).await;
        assert_eq!(download(&url, &dir).await.unwrap_err().status, Some(403));
        assert_eq!(std::fs::read(dir.join("model.part")).unwrap(), b"abc");
        download(&url, &dir).await.unwrap();
        let requests = requests.await.unwrap();
        assert!(requests[1..].iter().all(|r| r.contains("range: bytes=3-")));
        assert_eq!(std::fs::read(dir.join("model")).unwrap(), b"abcdef");
        assert!(!dir.join("model.part").exists());
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[tokio::test]
    async fn damaged_files_are_discarded_and_ignored_ranges_restart() {
        let dir = target("damaged");
        std::fs::write(dir.join("model.part"), "bad").unwrap();
        let (url, _) = server(&[SUFFIX, FULL]).await;
        let e = download(&url, &dir).await.unwrap_err();
        assert!(matches!(e.kind, Kind::HashMismatch));
        assert!(!dir.join("model.part").exists());
        assert!(!dir.join("model").exists());
        std::fs::write(dir.join("model.part"), "xxx").unwrap();
        download(&url, &dir).await.unwrap();
        assert_eq!(std::fs::read(dir.join("model")).unwrap(), b"abcdef");
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[tokio::test]
    async fn resumed_partials_seek_immediately_and_verify_from_disk_with_cancel() {
        use std::sync::atomic::{AtomicUsize, Ordering};

        let dir = target("verify");
        let part_path = dir.join("model.part");
        std::fs::write(&part_path, b"abc").unwrap();

        let opened = Partial::open(part_path.to_str().unwrap(), &|| false)
            .await
            .unwrap();
        assert_eq!(opened.received, 3);
        assert!(opened.hash.is_none());
        drop(opened);

        let fresh_path = dir.join("fresh.part");
        let fresh = Partial::open(fresh_path.to_str().unwrap(), &|| false)
            .await
            .unwrap();
        assert_eq!(fresh.received, 0);
        assert!(fresh.hash.is_some());
        drop(fresh);

        // Cancel right after Range transfer finishes, while post-download verification runs.
        let (url, _) = server(&[SUFFIX]).await;
        let settings = ClientSettings {
            base_url: None,
            connect_timeout_ms: None,
            timeout_ms: None,
            user_agent: None,
            max_redirects: None,
            throw_on_status: true,
        };
        let client = HttpClient::new(settings).unwrap();
        let completed = AtomicUsize::new(0);
        let options = RequestOptions {
            method: HttpMethod::Get,
            url: url.clone(),
            query: vec![],
            headers: vec![],
            timeout_ms: None,
            throw_on_status: None,
        };
        let err = client
            .download_file(
                options,
                dir.join("model").to_str().unwrap().into(),
                6,
                format!("{:x}", Sha256::digest(b"abcdef")),
                |bytes| {
                    if bytes == 6 {
                        completed.store(1, Ordering::SeqCst);
                    }
                },
                || completed.load(Ordering::SeqCst) == 1,
            )
            .await
            .unwrap_err();
        assert_eq!(err.message, "cancelled");
        assert_eq!(std::fs::read(&part_path).unwrap(), b"abcdef");

        // Next call sees received == size, verifies from disk with zero HTTP requests, and publishes.
        download("http://127.0.0.1:1", &dir).await.unwrap();
        assert_eq!(std::fs::read(dir.join("model")).unwrap(), b"abcdef");
        assert!(!part_path.exists());
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[tokio::test]
    async fn stops_immediately_at_exact_size_without_waiting_on_keep_alive() {
        let dir = target("keepalive");
        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let url = format!("http://{}", listener.local_addr().unwrap());
        let (hold_tx, hold_rx) = tokio::sync::oneshot::channel::<()>();
        let server_task = tokio::spawn(async move {
            let (mut socket, _) = listener.accept().await.unwrap();
            let mut buf = Vec::new();
            while !buf.ends_with(b"\r\n\r\n") {
                buf.push(socket.read_u8().await.unwrap());
            }
            // Send exact payload with keep-alive open (no Content-Length close).
            socket
                .write_all(b"HTTP/1.1 200 OK\r\nConnection: keep-alive\r\n\r\nabcdef")
                .await
                .unwrap();
            let _ = hold_rx.await;
        });

        tokio::time::timeout(Duration::from_secs(2), download(&url, &dir))
            .await
            .expect("download should not block waiting for an extra chunk")
            .unwrap();
        let _ = hold_tx.send(());
        server_task.await.unwrap();
        assert_eq!(std::fs::read(dir.join("model")).unwrap(), b"abcdef");
        std::fs::remove_dir_all(dir).unwrap();
    }
}
