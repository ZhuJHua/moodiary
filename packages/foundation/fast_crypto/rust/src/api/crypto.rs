use anyhow::Result;

type CryptoResult<T> = std::result::Result<T, CryptoError>;

pub fn aes_derive_key(
    salt: String,
    user_key: String,
    m_cost_kib: Option<u32>,
    t_cost: Option<u32>,
    p_cost: Option<u32>,
) -> CryptoResult<Vec<u8>> {
    crate::aes::derive_key(&salt, &user_key, m_cost_kib, t_cost, p_cost)
}

pub fn aes_encrypt(key: Vec<u8>, data: Vec<u8>) -> CryptoResult<Vec<u8>> {
    crate::aes::encrypt(key, data)
}

pub fn aes_decrypt(key: Vec<u8>, encrypted_data: Vec<u8>) -> CryptoResult<Vec<u8>> {
    crate::aes::decrypt(key, encrypted_data)
}

pub fn aes_encrypt_file(
    key: Vec<u8>,
    in_path: String,
    out_path: String,
    prefix: Vec<u8>,
) -> CryptoResult<()> {
    crate::aes::encrypt_file(key, &in_path, &out_path, &prefix)
}

pub fn aes_decrypt_file(
    key: Vec<u8>,
    in_path: String,
    out_path: String,
    skip_prefix: u32,
) -> CryptoResult<()> {
    crate::aes::decrypt_file(key, &in_path, &out_path, u64::from(skip_prefix))
}

pub fn argon2_hash(password: String) -> Result<String> {
    crate::password::hash(&password)
}

pub fn argon2_verify(hash: String, password: String) -> Result<bool> {
    crate::password::verify(&hash, &password)
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CryptoErrorKind {
    WrongMagic,
    InvalidFrame,
    KeyIdMismatch,
    AuthFailed,
    InvalidInput,
    Io,
}
#[derive(Debug)]
pub struct CryptoError {
    pub kind: CryptoErrorKind,
    pub message: String,
}

pub fn hkdf_sha256(
    salt: Vec<u8>,
    ikm: Vec<u8>,
    info: Vec<u8>,
    length: u32,
) -> Result<Vec<u8>, CryptoError> {
    crate::frame::derive(&salt, &ikm, &info, length as usize)
}
pub fn v2_key_id(dek: Vec<u8>) -> Result<Vec<u8>, CryptoError> {
    crate::frame::id(&dek)
}
pub fn seal_v2(dek: Vec<u8>, path: String, data: Vec<u8>) -> Result<Vec<u8>, CryptoError> {
    crate::frame::bytes(&dek, &path, &data, false)
}
pub fn seal_v2_file(
    dek: Vec<u8>,
    path: String,
    in_path: String,
    out_path: String,
) -> Result<(), CryptoError> {
    crate::frame::file(&dek, &path, &in_path, &out_path, false)
}
pub fn open_v2(dek: Vec<u8>, path: String, data: Vec<u8>) -> Result<Vec<u8>, CryptoError> {
    crate::frame::bytes(&dek, &path, &data, true)
}
pub fn open_v2_file(
    dek: Vec<u8>,
    path: String,
    in_path: String,
    out_path: String,
) -> Result<(), CryptoError> {
    crate::frame::file(&dek, &path, &in_path, &out_path, true)
}
