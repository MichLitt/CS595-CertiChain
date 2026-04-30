from pathlib import Path

from tools.hash_document import hash_file


def test_hash_file_known_vector(tmp_path: Path) -> None:
    # "" SHA-256 and keccak256 are well-known vectors
    empty = tmp_path / "empty.bin"
    empty.write_bytes(b"")
    sha, kec = hash_file(empty)
    assert sha == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    assert kec == "c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470"


def test_hash_file_content(tmp_path: Path) -> None:
    f = tmp_path / "hello.txt"
    f.write_bytes(b"hello")
    sha, kec = hash_file(f)
    assert len(sha) == 64
    assert len(kec) == 64
