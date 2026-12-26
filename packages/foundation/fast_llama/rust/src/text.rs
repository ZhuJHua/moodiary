/// Joins token bytes into text, holding back characters split between tokens.
#[derive(Default)]
pub struct TextDecoder {
    pending: Vec<u8>,
}

impl TextDecoder {
    pub fn push(&mut self, bytes: &[u8]) -> String {
        self.pending.extend_from_slice(bytes);
        let mut text = String::new();
        loop {
            let error = match std::str::from_utf8(&self.pending) {
                Ok(valid) => {
                    text.push_str(valid);
                    self.pending.clear();
                    return text;
                }
                Err(error) => error,
            };
            let valid = error.valid_up_to();
            text.push_str(&String::from_utf8_lossy(&self.pending[..valid]));
            let Some(invalid) = error.error_len() else {
                self.pending.drain(..valid);
                return text;
            };
            text.push(char::REPLACEMENT_CHARACTER);
            self.pending.drain(..valid + invalid);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn split_characters_wait_for_their_last_byte() {
        let mut decoder = TextDecoder::default();
        let pieces: Vec<_> = "中🛶a".bytes().map(|byte| decoder.push(&[byte])).collect();
        assert_eq!(pieces, ["", "", "中", "", "", "", "🛶", "a"]);
    }

    #[test]
    fn invalid_bytes_are_replaced_and_a_cut_character_is_dropped() {
        let mut decoder = TextDecoder::default();
        assert_eq!(decoder.push(b"a\xffb\xe4\xb8"), "a\u{fffd}b");
        assert_eq!(decoder.push(b""), "");
    }
}
