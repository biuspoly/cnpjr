"""Pequenas arrumações de texto, data e número que todas as fontes usam."""

from __future__ import annotations

import re
from datetime import date


def texto_ou_nada(valor) -> str | None:
    """Texto sem espaços repetidos; vazio, nulo ou só espaço vira None."""
    if valor is None:
        return None
    texto = re.sub(r"\s+", " ", str(valor)).strip()
    return texto or None


def data_ou_nada(valor) -> date | None:
    """Os 10 primeiros caracteres no formato AAAA-MM-DD; o que não for data vira None."""
    texto = texto_ou_nada(valor)
    if texto is None or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", texto[:10]):
        return None
    return date.fromisoformat(texto[:10])


def so_digitos(valor) -> str | None:
    if valor is None:
        return None
    digitos = re.sub(r"\D", "", str(valor))
    return digitos or None


def codigo_da_atividade(valor) -> str | None:
    """Código CNAE com 7 dígitos: 111301 (número) vira "0111301"; 0 ou vazio vira None."""
    digitos = so_digitos(valor)
    if digitos is None or int(digitos) == 0:
        return None
    return digitos.zfill(7)


def numero_brasileiro(valor) -> float | None:
    """120000000000 (número) ou "120000000000,00" (texto) viram 120000000000.0."""
    if valor is None:
        return None
    if isinstance(valor, (int, float)):
        return float(valor)
    texto = str(valor).strip()
    if not texto:
        return None
    if "," in texto:
        texto = texto.replace(".", "").replace(",", ".")
    return float(texto)
