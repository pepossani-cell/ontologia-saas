from __future__ import annotations

from pathlib import Path
import tempfile


def resolve_out_dir(*, root: Path, out_dir: str, default_rel: str) -> Path:
    """
    Resolve um diretório de saída com suporte a "@temp".

    Convenção:
    - out_dir == "@temp"
        -> <TEMP>/ontologia-cf/<default_rel>
    - out_dir começa com "@temp/"
        -> <TEMP>/ontologia-cf/<resto>
    - caso contrário:
        - se caminho relativo -> relativo ao root do repo
        - se absoluto -> usado como está
    """
    raw = (out_dir or "").strip()
    if not raw:
        raw = "@temp"

    if raw == "@temp":
        return Path(tempfile.gettempdir()) / "ontologia-cf" / default_rel

    prefix = "@temp/"
    if raw.startswith(prefix):
        rel = raw[len(prefix) :]
        return Path(tempfile.gettempdir()) / "ontologia-cf" / rel

    p = Path(raw)
    if not p.is_absolute():
        p = root / p
    return p

