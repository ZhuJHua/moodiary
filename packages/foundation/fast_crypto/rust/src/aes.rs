use crate::api::crypto::{CryptoError, CryptoErrorKind as Kind};
use ring::{
    aead::{AES_256_GCM, Aad, LessSafeKey, MAX_TAG_LEN, NONCE_LEN, Nonce, UnboundKey},
    rand::{self, SecureRandom},
};
use std::io::{Read, Seek, Write};

type Result<T> = std::result::Result<T, CryptoError>;

fn err(kind: Kind, message: impl Into<String>) -> CryptoError {
    CryptoError {
        kind,
        message: message.into(),
    }
}

pub fn derive_key(
    salt: &str,
    user_key: &str,
    m_cost_kib: Option<u32>,
    t_cost: Option<u32>,
    p_cost: Option<u32>,
) -> Result<Vec<u8>> {
    const OUT_LEN: usize = 32;

    let params = argon2::Params::new(
        m_cost_kib.unwrap_or(64 * 1024),
        t_cost.unwrap_or(3),
        p_cost.unwrap_or(4),
        Some(OUT_LEN),
    )
    .map_err(|e| err(Kind::InvalidInput, format!("argon2 params: {e}")))?;
    let kdf = argon2::Argon2::new(argon2::Algorithm::Argon2id, argon2::Version::V0x13, params);
    let mut out = [0u8; OUT_LEN];
    kdf.hash_password_into(user_key.as_bytes(), salt.as_bytes(), &mut out)
        .map_err(|e| err(Kind::InvalidInput, format!("argon2id: {e}")))?;
    Ok(out.to_vec())
}

pub fn encrypt(key: Vec<u8>, mut data: Vec<u8>) -> Result<Vec<u8>> {
    let key =
        UnboundKey::new(&AES_256_GCM, &key).map_err(|_| err(Kind::InvalidInput, "invalid key"))?;
    let key = LessSafeKey::new(key);

    let mut nonce_bytes = [0u8; 12];
    let rng = rand::SystemRandom::new();
    rng.fill(&mut nonce_bytes)
        .map_err(|_| err(Kind::Io, "rng failed"))?;
    let nonce = Nonce::assume_unique_for_key(nonce_bytes);

    data.reserve(16);
    key.seal_in_place_append_tag(nonce, Aad::empty(), &mut data)
        .map_err(|_| err(Kind::InvalidInput, "seal failed"))?;

    let mut encrypted_data = nonce_bytes.to_vec();
    encrypted_data.extend_from_slice(&data);
    Ok(encrypted_data)
}

pub fn decrypt(key: Vec<u8>, mut encrypted_data: Vec<u8>) -> Result<Vec<u8>> {
    if encrypted_data.len() < NONCE_LEN + MAX_TAG_LEN {
        return Err(err(Kind::InvalidFrame, "ciphertext too short"));
    }

    let key =
        UnboundKey::new(&AES_256_GCM, &key).map_err(|_| err(Kind::InvalidInput, "invalid key"))?;
    let key = LessSafeKey::new(key);

    let nonce = Nonce::try_assume_unique_for_key(&encrypted_data[..NONCE_LEN])
        .map_err(|_| err(Kind::InvalidFrame, "invalid nonce"))?;

    let plain_len = key
        .open_within(nonce, Aad::empty(), &mut encrypted_data, NONCE_LEN..)
        .map_err(|_| err(Kind::AuthFailed, "authentication failed"))?
        .len();
    encrypted_data.truncate(plain_len);
    Ok(encrypted_data)
}

pub fn encrypt_file(key: Vec<u8>, in_path: &str, out_path: &str, prefix: &[u8]) -> Result<()> {
    let key =
        UnboundKey::new(&AES_256_GCM, &key).map_err(|_| err(Kind::InvalidInput, "invalid key"))?;
    let key = LessSafeKey::new(key);

    let meta = std::fs::metadata(in_path)?;
    let mut data = Vec::with_capacity(meta.len() as usize + 16);
    std::fs::File::open(in_path)?.read_to_end(&mut data)?;

    let mut nonce_bytes = [0u8; 12];
    rand::SystemRandom::new()
        .fill(&mut nonce_bytes)
        .map_err(|_| err(Kind::Io, "rng failed"))?;
    key.seal_in_place_append_tag(
        Nonce::assume_unique_for_key(nonce_bytes),
        Aad::empty(),
        &mut data,
    )
    .map_err(|_| err(Kind::InvalidInput, "seal failed"))?;

    let mut out = std::io::BufWriter::new(std::fs::File::create(out_path)?);
    out.write_all(prefix)?;
    out.write_all(&nonce_bytes)?;
    out.write_all(&data)?;
    out.flush()?;
    Ok(())
}

pub fn decrypt_file(key: Vec<u8>, in_path: &str, out_path: &str, skip_prefix: u64) -> Result<()> {
    let key =
        UnboundKey::new(&AES_256_GCM, &key).map_err(|_| err(Kind::InvalidInput, "invalid key"))?;
    let key = LessSafeKey::new(key);

    let mut file = std::fs::File::open(in_path)?;
    file.seek(std::io::SeekFrom::Start(skip_prefix))?;
    let mut data = Vec::new();
    let len = usize::try_from(
        file.metadata()?
            .len()
            .checked_sub(skip_prefix)
            .ok_or_else(|| err(Kind::InvalidFrame, "short file"))?,
    )
    .map_err(|_| err(Kind::InvalidInput, "file too large"))?;
    data.try_reserve_exact(len)
        .map_err(|_| err(Kind::Io, "out of memory"))?;
    data.resize(len, 0);
    file.read_exact(&mut data)?;
    if file.read(&mut [0])? != 0 {
        return Err(err(Kind::Io, "file changed"));
    }
    if data.len() < 12 + 16 {
        return Err(err(Kind::InvalidFrame, "ciphertext too short"));
    }

    let (nonce_bytes, body) = data.split_at_mut(12);
    let nonce = Nonce::try_assume_unique_for_key(nonce_bytes)
        .map_err(|_| err(Kind::InvalidFrame, "invalid nonce"))?;
    let plain_len = key
        .open_in_place(nonce, Aad::empty(), body)
        .map_err(|_| err(Kind::AuthFailed, "authentication failed"))?
        .len();

    let mut out = std::io::BufWriter::new(std::fs::File::create(out_path)?);
    out.write_all(&body[..plain_len])?;
    out.flush()?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn derive_key_is_deterministic() {
        let key1 = derive_key("moodiary", "password456", None, None, None).unwrap();
        let key2 = derive_key("moodiary", "password456", None, None, None).unwrap();
        assert_eq!(key1, key2);
        assert_eq!(key1.len(), 32);
    }

    #[test]
    fn encrypt_decrypt_roundtrip() {
        let key = derive_key("moodiary", "testpassword", None, None, None).unwrap();
        let original_data = b"Hello Flutter Rust Bridge!".to_vec();
        let encrypted = encrypt(key.clone(), original_data.clone()).unwrap();
        let decrypted = decrypt(key, encrypted).unwrap();
        assert_eq!(original_data, decrypted);
    }

    #[test]
    fn derive_key_rejects_short_salt() {
        let err = derive_key("short", "any", None, None, None).unwrap_err();
        assert_eq!(err.kind, Kind::InvalidInput);
        assert!(err.message.contains("salt"));
    }

    #[test]
    fn encrypt_file_matches_in_memory_format() {
        let key = derive_key("moodiary", "filepassword", None, None, None).unwrap();
        let dir = std::env::temp_dir().join(format!("moodiary-aes-file-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let src = dir.join("plain.bin");
        let enc = dir.join("enc.bin");
        let dec = dir.join("dec.bin");
        let payload = vec![7u8; 300 * 1024];
        std::fs::write(&src, &payload).unwrap();

        let magic = b"MD-ENC-V1\n";
        encrypt_file(
            key.clone(),
            src.to_str().unwrap(),
            enc.to_str().unwrap(),
            magic,
        )
        .unwrap();

        let on_disk = std::fs::read(&enc).unwrap();
        assert_eq!(&on_disk[..magic.len()], magic);
        assert_eq!(
            decrypt(key.clone(), on_disk[magic.len()..].to_vec()).unwrap(),
            payload
        );

        decrypt_file(
            key,
            enc.to_str().unwrap(),
            dec.to_str().unwrap(),
            magic.len() as u64,
        )
        .unwrap();
        assert_eq!(std::fs::read(&dec).unwrap(), payload);

        std::fs::remove_dir_all(&dir).ok();
    }

    #[test]
    fn decrypt_file_reads_what_in_memory_encrypt_wrote() {
        let key = derive_key("moodiary", "interop", None, None, None).unwrap();
        let dir = std::env::temp_dir().join(format!("moodiary-aes-interop-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let enc = dir.join("enc.bin");
        let dec = dir.join("dec.bin");
        let payload = b"legacy object written by the in-memory path".to_vec();

        let mut bytes = b"MD-ENC-V1\n".to_vec();
        bytes.extend_from_slice(&encrypt(key.clone(), payload.clone()).unwrap());
        std::fs::write(&enc, &bytes).unwrap();

        decrypt_file(key, enc.to_str().unwrap(), dec.to_str().unwrap(), 10).unwrap();
        assert_eq!(std::fs::read(&dec).unwrap(), payload);

        std::fs::remove_dir_all(&dir).ok();
    }

    #[test]
    fn decrypt_short_input_is_invalid_frame() {
        let err = decrypt(vec![0u8; 32], vec![1, 2, 3]).unwrap_err();
        assert_eq!(err.kind, Kind::InvalidFrame);
    }

    #[test]
    fn decrypt_tampered_or_wrong_key_is_auth_failed() {
        let key = vec![7u8; 32];
        let mut sealed = encrypt(key.clone(), b"hello".to_vec()).unwrap();
        assert_eq!(
            decrypt(vec![8u8; 32], sealed.clone()).unwrap_err().kind,
            Kind::AuthFailed
        );
        let last = sealed.len() - 1;
        sealed[last] ^= 1;
        assert_eq!(decrypt(key, sealed).unwrap_err().kind, Kind::AuthFailed);
    }

    #[test]
    fn decrypt_file_truncated_is_auth_failed_and_missing_is_io() {
        let dir = std::env::temp_dir().join(format!("fc-trunc-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let (src, enc, dec) = (dir.join("s"), dir.join("e"), dir.join("d"));
        std::fs::write(&src, vec![1u8; 4096]).unwrap();
        let key = vec![3u8; 32];
        let p = |p: &std::path::Path| p.to_str().unwrap().to_owned();
        encrypt_file(key.clone(), &p(&src), &p(&enc), b"").unwrap();
        let sealed = std::fs::read(&enc).unwrap();
        std::fs::write(&enc, &sealed[..sealed.len() / 2]).unwrap();
        assert_eq!(
            decrypt_file(key.clone(), &p(&enc), &p(&dec), 0)
                .unwrap_err()
                .kind,
            Kind::AuthFailed
        );
        assert_eq!(
            decrypt_file(key, &p(&dir.join("missing")), &p(&dec), 0)
                .unwrap_err()
                .kind,
            Kind::Io
        );
        std::fs::remove_dir_all(&dir).ok();
    }
}
