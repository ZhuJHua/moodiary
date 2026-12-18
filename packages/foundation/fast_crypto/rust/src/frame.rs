use crate::api::crypto::{
    CryptoError as Error,
    CryptoErrorKind::{self as Kind, *},
};
use ring::{
    aead::*,
    hkdf,
    rand::{SecureRandom, SystemRandom},
};
use std::{
    fs::File,
    io::{self, BufRead, BufReader, Read, Write},
};
type Result<T> = std::result::Result<T, Error>;
const MAGIC: &[u8] = b"MD-ENC-V2\n";
const ROOT: &[u8] = b"moodiary-sync";
impl From<Kind> for Error {
    fn from(kind: Kind) -> Self {
        Self {
            kind,
            message: format!("{kind:?}"),
        }
    }
}
impl From<io::Error> for Error {
    fn from(e: io::Error) -> Self {
        Self {
            kind: Io,
            message: e.to_string(),
        }
    }
}
struct Size(usize);
impl hkdf::KeyType for Size {
    fn len(&self) -> usize {
        self.0
    }
}
pub fn derive(salt: &[u8], ikm: &[u8], info: &[u8], length: usize) -> Result<Vec<u8>> {
    let root = hkdf::Salt::new(hkdf::HKDF_SHA256, salt).extract(ikm);
    let labels = [info];
    let key = root
        .expand(&labels, Size(length))
        .map_err(|_| InvalidInput)?;
    let mut out = vec![0; length];
    key.fill(&mut out).map_err(|_| InvalidInput)?;
    Ok(out)
}
pub fn id(dek: &[u8]) -> Result<Vec<u8>> {
    if dek.len() != 32 {
        return Err(InvalidInput.into());
    }
    derive(ROOT, dek, b"key-id/v2", 16)
}
struct Frame {
    header: [u8; 59],
    key: LessSafeKey,
    aad: Vec<u8>,
    opening: bool,
}
impl Frame {
    fn prepare(dek: &[u8], path: &str, reader: &mut impl Read, opening: bool) -> Result<Self> {
        let mut h = [0; 59];
        let key_id = id(dek)?;
        if opening {
            reader.take(10).read_exact(&mut h[..10]).map_err(short)?;
            if &h[..10] != MAGIC {
                return Err(WrongMagic.into());
            }
            reader.read_exact(&mut h[10..]).map_err(short)?;
            #[allow(deprecated)]
            ring::constant_time::verify_slices_are_equal(&key_id, &h[10..26])
                .map_err(|_| KeyIdMismatch)?;
            if !(12..=20).contains(&h[26]) {
                return Err(InvalidFrame.into());
            }
        } else {
            h[..10].copy_from_slice(MAGIC);
            h[10..26].copy_from_slice(&key_id);
            h[26] = 16;
            SystemRandom::new().fill(&mut h[27..]).map_err(|_| Io)?;
        }
        Self::new(dek, path, h, opening)
    }
    fn new(dek: &[u8], path: &str, header: [u8; 59], opening: bool) -> Result<Self> {
        let enc = derive(ROOT, dek, b"enc/v2", 32)?;
        let obj = derive(&header[27..], &enc, b"obj/v2", 32)?;
        let key = LessSafeKey::new(UnboundKey::new(&AES_256_GCM, &obj).map_err(|_| InvalidInput)?);
        let aad = [
            b"moodiary-sync/v2\0".as_slice(),
            &header,
            &(path.len() as u16).to_be_bytes(),
            path.as_bytes(),
        ]
        .concat();
        Ok(Self {
            header,
            key,
            aad,
            opening,
        })
    }
    fn run(&self, source: impl Read, mut output: impl Write) -> Result<()> {
        let mut reader = BufReader::new(source);
        if !self.opening {
            output.write_all(&self.header)?
        }
        let size = 1usize << self.header[26];
        let limit = size + if self.opening { 16 } else { 0 };
        let mut buf = vec![0; limit];
        let mut index = 0u32;
        loop {
            let mut n = 0;
            while n < limit {
                match reader.read(&mut buf[n..]) {
                    Ok(0) => break,
                    Ok(k) => n += k,
                    Err(e) if e.kind() == io::ErrorKind::Interrupted => continue,
                    Err(e) => return Err(e.into()),
                }
            }
            let last = reader.fill_buf()?.is_empty();
            let mut nonce = [0; 12];
            nonce[7..11].copy_from_slice(&index.to_be_bytes());
            nonce[11] = last.into();
            let nonce = Nonce::assume_unique_for_key(nonce);
            let aad = Aad::from(&self.aad);
            if self.opening {
                if n < 16 || (index > 0 && n == 16) {
                    return Err(InvalidFrame.into());
                }
                let plain = self
                    .key
                    .open_in_place(nonce, aad, &mut buf[..n])
                    .map_err(|_| AuthFailed)?;
                output.write_all(plain)?;
            } else {
                let tag = self
                    .key
                    .seal_in_place_separate_tag(nonce, aad, &mut buf[..n])
                    .map_err(|_| AuthFailed)?;
                output.write_all(&buf[..n])?;
                output.write_all(tag.as_ref())?;
            }
            if last {
                break;
            }
            index = index.checked_add(1).ok_or(InvalidFrame)?;
        }
        output.flush()?;
        Ok(())
    }
}
fn short(e: io::Error) -> Error {
    if e.kind() == io::ErrorKind::UnexpectedEof {
        InvalidFrame.into()
    } else {
        e.into()
    }
}
fn validate(dek: &[u8], path: &str) -> Result<()> {
    if dek.len() != 32
        || path.is_empty()
        || path.len() > 65535
        || path.starts_with('/')
        || path.contains('\\')
    {
        return Err(InvalidInput.into());
    }
    Ok(())
}
pub fn bytes(dek: &[u8], path: &str, mut data: &[u8], opening: bool) -> Result<Vec<u8>> {
    validate(dek, path)?;
    let frame = Frame::prepare(dek, path, &mut data, opening)?;
    let mut out = Vec::new();
    frame.run(data, &mut out)?;
    Ok(out)
}
pub fn file(dek: &[u8], path: &str, input: &str, output: &str, opening: bool) -> Result<()> {
    validate(dek, path)?;
    if input == output {
        return Err(InvalidInput.into());
    }
    let mut src = File::open(input)?;
    let frame = Frame::prepare(dek, path, &mut src, opening)?;
    let out = File::create_new(output)?;
    let result = frame.run(src, out);
    if result.is_err() {
        let _ = std::fs::remove_file(output);
    }
    result
}

#[cfg(test)]
mod tests {
    use super::*;
    const DEK: [u8; 32] = [0; 32];
    fn frame(n: usize) -> Vec<u8> {
        let mut h = [0; 59];
        h[..10].copy_from_slice(MAGIC);
        h[10..26].copy_from_slice(&id(&DEK).unwrap());
        h[26] = 12;
        let mut output = Vec::new();
        Frame::new(&DEK, "a", h, false)
            .unwrap()
            .run(&vec![73; n][..], &mut output)
            .unwrap();
        output
    }
    #[test]
    fn vector_and_boundaries() {
        assert_eq!(
            id(&DEK).unwrap(),
            [
                24, 145, 90, 94, 152, 195, 248, 8, 51, 83, 245, 69, 193, 239, 43, 209
            ]
        );
        assert_eq!(
            &frame(0)[59..],
            &[
                153, 50, 67, 82, 137, 195, 86, 148, 190, 6, 193, 147, 230, 49, 101, 252
            ]
        );
        for n in [0usize, 1, 4096, 8192, 8193, 65536, 131072, 131073] {
            let f = frame(n);
            assert_eq!(f.len(), 59 + n + 16 * n.div_ceil(4096).max(1));
            assert_eq!(bytes(&DEK, "a", &f, true).unwrap(), vec![73; n]);
            let sealed = bytes(&DEK, "视频/a", &vec![1; n], false).unwrap();
            assert_eq!(sealed[26], 16);
            assert_eq!(bytes(&DEK, "视频/a", &sealed, true).unwrap(), vec![1; n]);
        }
    }
    #[test]
    fn rejects_changes() {
        let f = frame(8193);
        let err = |data: &[u8]| bytes(&DEK, "a", data, true).unwrap_err().kind;
        for (i, kind) in [
            (0, WrongMagic),
            (10, KeyIdMismatch),
            (26, InvalidFrame),
            (27, AuthFailed),
            (60, AuthFailed),
        ] {
            let mut bad = f.clone();
            bad[i] ^= 32;
            assert_eq!(err(&bad), kind);
        }
        for n in [1, 58, 59, 70, 75, 59 + 4112, 59 + 8224, f.len() - 1] {
            let _ = err(&f[..n]);
        }
        let mut extra = f.clone();
        extra.push(1);
        assert_eq!(err(&extra), AuthFailed);
        let mut reordered = f.clone();
        reordered[59..59 + 8224].rotate_left(4112);
        assert_eq!(err(&reordered), AuthFailed);
        assert_eq!(bytes(&DEK, "b", &f, true).unwrap_err().kind, AuthFailed);
        for path in ["", "/bad", "a\\b", &"a".repeat(65536)] {
            assert_eq!(bytes(&DEK, path, &f, true).unwrap_err().kind, InvalidInput);
        }
        assert_eq!(bytes(&[], "a", &f, true).unwrap_err().kind, InvalidInput);
    }
    #[test]
    fn file_round_trip_and_cleanup() {
        let root = std::env::temp_dir().join(format!("md-frame-{}", std::process::id()));
        std::fs::create_dir(&root).unwrap();
        let src = root.join("in");
        let dst = root.join("out");
        let out = root.join("plain");
        let (a, b, c) = (
            src.to_str().unwrap(),
            dst.to_str().unwrap(),
            out.to_str().unwrap(),
        );
        assert_eq!(file(&DEK, "p", a, a, true).unwrap_err().kind, InvalidInput);
        assert_eq!(file(&DEK, "p", a, b, true).unwrap_err().kind, Io);
        std::fs::write(a, vec![23; 131072]).unwrap();
        file(&DEK, "p", a, b, false).unwrap();
        assert_eq!(file(&DEK, "q", b, c, true).unwrap_err().kind, AuthFailed);
        assert!(!out.exists());
        file(&DEK, "p", b, c, true).unwrap();
        assert_eq!(std::fs::read(c).unwrap(), std::fs::read(a).unwrap());
        std::fs::remove_dir_all(root).unwrap();
    }
}
