// Source Code Line Counting Utility (cloc)
// Duplicate File Content Detection

FNV1A_OFFSET_BASIS_64 :: cast(u64) 0xCBF29CE484222325;
FNV1A_PRIME_64        :: cast(u64) 0x00000100000001B3;

Content_Signature :: struct {
    byte_length:  s64;
    fnv1a_digest: u64;
}

compute_content_signature :: (content: string) -> Content_Signature {
    digest := FNV1A_OFFSET_BASIS_64;
    for index: 0..content.count - 1 {
        digest ^= cast(u64) content[index];
        digest *= FNV1A_PRIME_64;
    }

    signature: Content_Signature;
    signature.byte_length  = content.count;
    signature.fnv1a_digest = digest;
    return signature;
}

hash_content_signature :: (signature: Content_Signature) -> u32 {
    folded := signature.fnv1a_digest ^ (signature.fnv1a_digest >> 32);
    folded ^= cast(u64) signature.byte_length;
    return cast,trunc(u32) folded;
}

compare_content_signatures :: (left: Content_Signature, right: Content_Signature) -> bool {
    return left.byte_length == right.byte_length && left.fnv1a_digest == right.fnv1a_digest;
}

Duplicate_Detector :: struct {
    seen_signatures: Table(Content_Signature, string, hash_content_signature, compare_content_signatures);
}

initialize_duplicate_detector :: (detector: *Duplicate_Detector) {
    init(*detector.seen_signatures, 256);
}

deinitialize_duplicate_detector :: (detector: *Duplicate_Detector) {
    for path, signature: detector.seen_signatures {
        free(path);
    }
    deinit(*detector.seen_signatures);
}

record_or_detect_duplicate :: (detector: *Duplicate_Detector, file_path: string, content: string) -> (is_duplicate: bool, original_path: string) {
    signature := compute_content_signature(content);
    existing_path, found := table_find(*detector.seen_signatures, signature);
    if found {
        return true, existing_path;
    }

    table_set(*detector.seen_signatures, signature, copy_string(file_path));
    return false, "";
}

#scope_file

#import "Basic";
#import "Hash_Table";
