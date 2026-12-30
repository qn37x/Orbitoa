#!/usr/bin/env python3
"""AI Beta Tester Auditor for Livii (iOS 26 / SwiftUI / SwiftData / MLX)."""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import sys
from pathlib import Path
from typing import Any

from google import genai
from google.genai import types
from PIL import Image

MAX_SCREENSHOTS = 18
MAX_IMAGE_LONG_EDGE = 1280
MAX_LOG_LINES = 250
MAX_CRASH_LINES = 120

LOG_FILTER_REGEX = re.compile(
    r"(error|fault|fatal|exception|crash|assert|swiftdata|autolayout|"
    r"constraint|warning|jetsam|oom|memory|unhandled|nil|timeout|mlx|litert)",
    re.IGNORECASE,
)

SYSTEM_PROMPT = """Eres un QA Lead y Beta Tester senior auditando la app nativa de iOS **Livii** (Swift 6, SwiftUI, SwiftData, iOS 26 Liquid Glass).
Tu objetivo es producir un reporte de bugs accionable, conciso y determinista para que un agente de código corrija los problemas sin desperdiciar tokens.

Criterios estrictos de auditoría para Livii:
1. **Crashes y estabilidad (P0):** Cualquier `.ips`, `EXC_BAD_ACCESS`, `EXC_BREAKPOINT`, fallo de SwiftData, Jetsam/OOM o paso fallido en Maestro.
2. **Flujos rotos o estados colgados (P0/P1):** Pantallas en blanco, spinners infinitos, botones sin respuesta, teclados que tapan el input, tarjetas de IA rotas.
3. **Regresiones visuales y de diseño (P1/P2):**
   - Paleta oficial (soporta Light Mode y OLED Dark Mode): en OLED Dark usa superficies `#000000`/`#141414`/`#1F1F1F` + botones primarios Cosmic Latte (`#FFF8E7`) con tinta `#111111`; en Light Mode usa superficies claras (`#FEFEFC`/`#F8F4EC`) + botones primarios carbón (`#1F1F1F`) con texto Cosmic Latte (`#FFF8E7`). Renderizar en Light Mode NO es un bug por sí mismo; reporta solo problemas reales de contraste (<4.5:1 texto, <3:1 botones) o **morados/violetas** en acentos/botones.
   - Tipografía: texto truncado, solapado, contrastes ilegibles o elementos cortados por safe areas / Dynamic Island.
   - Branding: exclusivamente **Livii** (nunca nombres internos de modelos ni marcas antiguas).

Reglas de salida:
- Reporta SOLO bugs reales respaldados por las capturas, logs o XML de Maestro.
- Ordena los bugs de mayor a menor severidad (`P0`, `P1`, `P2`).
- Cada bug debe incluir un criterio de aceptación verificable en `LiviiAppTests` o Maestro.
"""

REPORT_SCHEMA: dict[str, Any] = {
    "type": "OBJECT",
    "properties": {
        "overall_status": {"type": "STRING", "enum": ["PASS", "WARN", "FAIL"]},
        "summary": {"type": "STRING"},
        "bugs": {
            "type": "ARRAY",
            "items": {
                "type": "OBJECT",
                "properties": {
                    "severity": {"type": "STRING", "enum": ["P0", "P1", "P2"]},
                    "title": {"type": "STRING"},
                    "flow_step": {"type": "STRING"},
                    "screenshot": {"type": "STRING"},
                    "expected": {"type": "STRING"},
                    "observed": {"type": "STRING"},
                    "log_evidence": {"type": "STRING"},
                    "probable_area": {"type": "STRING"},
                    "acceptance_criteria": {"type": "STRING"},
                },
                "required": [
                    "severity",
                    "title",
                    "flow_step",
                    "expected",
                    "observed",
                    "probable_area",
                    "acceptance_criteria",
                ],
            },
        },
    },
    "required": ["overall_status", "summary", "bugs"],
}


def load_filtered_logs(log_path: Path) -> str:
    if not log_path.exists():
        return "(No se encontró sim_logs.txt)"
    lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines()
    matched = [ln for ln in lines if LOG_FILTER_REGEX.search(ln)]
    if not matched:
        return f"(0 líneas de error/warning en {len(lines)} líneas totales de log)"
    return "\n".join(matched[-MAX_LOG_LINES:])


def load_crashes(crash_dir: Path) -> str:
    if not crash_dir.exists():
        return "(Sin crash reports)"
    files = sorted(list(crash_dir.glob("*.ips")) + list(crash_dir.glob("*.crash")))
    if not files:
        return "(Sin crash reports)"
    chunks = []
    for f in files[:5]:
        content = f.read_text(encoding="utf-8", errors="replace").splitlines()
        chunks.append(f"### {f.name}\n" + "\n".join(content[:MAX_CRASH_LINES]))
    return "\n\n".join(chunks)


def load_junit(junit_path: Path) -> str:
    if not junit_path.exists():
        return "(Sin reporte JUnit de Maestro)"
    return junit_path.read_text(encoding="utf-8", errors="replace")[:8000]


def prepare_screenshots(screenshots_dir: Path) -> list[tuple[str, bytes]]:
    if not screenshots_dir.exists():
        return []
    paths = sorted(
        p for p in screenshots_dir.iterdir()
        if p.suffix.lower() in {".png", ".jpg", ".jpeg"}
    )[:MAX_SCREENSHOTS]
    prepared: list[tuple[str, bytes]] = []
    for p in paths:
        try:
            with Image.open(p) as img:
                img = img.convert("RGB")
                w, h = img.size
                long_edge = max(w, h)
                if long_edge > MAX_IMAGE_LONG_EDGE:
                    scale = MAX_IMAGE_LONG_EDGE / float(long_edge)
                    img = img.resize((int(w * scale), int(h * scale)), Image.Resampling.LANCZOS)
                buf = io.BytesIO()
                img.save(buf, format="JPEG", quality=82)
                prepared.append((p.name, buf.getvalue()))
        except Exception as exc:
            print(f"[warn] No se pudo procesar {p.name}: {exc}", file=sys.stderr)
    return prepared


def render_markdown(data: dict[str, Any]) -> str:
    lines: list[str] = [
        "# BETA_BUG_REPORT — Livii",
        "",
        f"**Estado general:** `{data.get('overall_status', 'WARN')}`",
        "",
        data.get("summary", "").strip(),
        "",
        "## Instrucciones para el agente de código",
        "- Corrige en orden `P0` -> `P1` (deja `P2` para el final).",
        "- Mantén la nomenclatura exclusiva `Livii` (`LiviiApp`, `LiviiWidgets`, `LiviiAppTests`, `LiviiDesignSystem`) y paleta `#FFF8E7` / `#111111` (cero morados).",
        "- Agrega o actualiza pruebas en `LiviiAppTests` por cada `P0`/`P1` corregido.",
        "- Valida con `verify_swift.py --strict` y `swiftlint lint --strict` (sin `[skip ci]`).",
        "",
    ]
    bugs = data.get("bugs", [])
    if not bugs:
        lines.append("## Bugs detectados\n\nNo se detectaron bugs en esta corrida.")
        return "\n".join(lines) + "\n"
    lines.append(f"## Bugs detectados ({len(bugs)})")
    lines.append("")
    for idx, bug in enumerate(bugs, start=1):
        lines.append(f"### {idx}. [{bug.get('severity', 'P1')}] {bug.get('title', 'Sin título')}")
        lines.append(f"- **Flujo / Paso:** {bug.get('flow_step', 'N/A')}")
        if bug.get("screenshot"):
            lines.append(f"- **Screenshot:** `{bug['screenshot']}`")
        lines.append(f"- **Esperado:** {bug.get('expected', 'N/A')}")
        lines.append(f"- **Observado:** {bug.get('observed', 'N/A')}")
        if bug.get("log_evidence"):
            lines.append(f"- **Evidencia (log/crash):** `{bug['log_evidence']}`")
        lines.append(f"- **Área probable:** {bug.get('probable_area', 'N/A')}")
        lines.append(f"- **Criterio de aceptación:** {bug.get('acceptance_criteria', 'N/A')}")
        lines.append("")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="AI Beta Tester Auditor for Livii")
    parser.add_argument("--artifacts-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=Path("BETA_BUG_REPORT.md"))
    args = parser.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        print("Error: falta la variable de entorno GEMINI_API_KEY.", file=sys.stderr)
        return 1

    model_name = os.environ.get("GEMINI_MODEL", "gemini-helium")
    fallback_model = os.environ.get("GEMINI_FALLBACK_MODEL", "gemini-3.5-flash-lite")
    screenshots = prepare_screenshots(args.artifacts_dir / "screenshots")
    filtered_logs = load_filtered_logs(args.artifacts_dir / "sim_logs.txt")
    crashes = load_crashes(args.artifacts_dir / "crashes")
    junit_xml = load_junit(args.artifacts_dir / "maestro_junit.xml")

    parts: list[Any] = [
        "Audita la siguiente corrida de beta testing de Livii y devuelve el JSON estructurado.\n\n"
        f"## Maestro JUnit\n```xml\n{junit_xml}\n```\n\n"
        f"## Crash Reports (.ips)\n```\n{crashes}\n```\n\n"
        f"## Logs filtrados de LiviiApp\n```\n{filtered_logs}\n```\n\n"
        f"## Screenshots adjuntos ({len(screenshots)}):\n"
        + "\n".join(f"- {name}" for name, _ in screenshots)
    ]
    for name, img_bytes in screenshots:
        parts.append(f"Captura `{name}`:")
        parts.append(types.Part.from_bytes(data=img_bytes, mime_type="image/jpeg"))

    client = genai.Client(api_key=api_key)
    used_model = model_name
    try:
        response = client.models.generate_content(
            model=model_name,
            contents=parts,
            config=types.GenerateContentConfig(
                system_instruction=SYSTEM_PROMPT,
                response_mime_type="application/json",
                response_schema=REPORT_SCHEMA,
                temperature=0.1,
            ),
        )
    except Exception as exc:
        if fallback_model and fallback_model != model_name:
            print(
                f"[warn] {model_name} falló ({exc}); reintentando con {fallback_model}",
                file=sys.stderr,
            )
            used_model = fallback_model
            response = client.models.generate_content(
                model=fallback_model,
                contents=parts,
                config=types.GenerateContentConfig(
                    system_instruction=SYSTEM_PROMPT,
                    response_mime_type="application/json",
                    response_schema=REPORT_SCHEMA,
                    temperature=0.1,
                ),
            )
        else:
            raise

    report_data = json.loads(response.text)
    (args.artifacts_dir / "beta_report.json").write_text(
        json.dumps(report_data, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(render_markdown(report_data), encoding="utf-8")
    print(f"[ok] Reporte generado en {args.output} (modelo={used_model}, estado={report_data.get('overall_status')}, bugs={len(report_data.get('bugs', []))})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
