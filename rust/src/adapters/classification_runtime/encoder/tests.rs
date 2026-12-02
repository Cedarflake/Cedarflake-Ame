use super::*;

#[test]
fn text_encoding_preserves_normalization_and_frames_case_equivalent_descriptions_identically() {
    let tokenizer = Tokenizer::from_bytes(
        br#"{
            "version":"1.0", "truncation":null, "padding":null, "added_tokens":[],
            "normalizer":{"type":"NFC"}, "pre_tokenizer":{"type":"Whitespace"},
            "post_processor":null, "decoder":null,
            "model":{"type":"WordLevel", "vocab":{"<pad>":0,"<eos>":1,"<unk>":2,"cat":3,"caf\u00e9":4}, "unk_token":"<unk>"}
        }"#,
    )
    .unwrap();
    let tokenizer = configure_tokenizer(tokenizer).unwrap();
    let upper = tokenizer.encode("CAT CAFÉ", true).unwrap();
    let lower = tokenizer.encode("cat cafe\u{301}", true).unwrap();
    assert_eq!(upper.get_ids(), lower.get_ids());
    assert_eq!(&upper.get_ids()[..3], &[3, 4, 1]);
    assert_eq!(upper.len(), TOKENS);
    assert!(upper.get_ids()[3..].iter().all(|id| *id == 0));

    let long = tokenizer.encode("CAT ".repeat(TOKENS), true).unwrap();
    assert_eq!(long.len(), TOKENS);
    assert_eq!(long.get_ids()[TOKENS - 1], 1);
    assert!(long.get_ids()[..TOKENS - 1].iter().all(|id| *id == 3));
}
