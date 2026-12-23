"""Conferência e formatação do CNPJ, inclusive o alfanumérico (com letras).

Desde julho de 2026 a Receita Federal dá CNPJ com letras nas 12 primeiras
posições (IN RFB 2.229/2024); os 2 dígitos verificadores continuam números. A
conta é a mesma de sempre, com cada caractere valendo o código ASCII menos 48
(o "0" vale 0, o "9" vale 9, o "A" vale 17, o "Z" vale 42).
"""

from __future__ import annotations

import random
import re

PESOS_DO_PRIMEIRO_DIGITO = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
PESOS_DO_SEGUNDO_DIGITO = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
FORMATO_DO_CNPJ = r"[A-Z0-9]{12}[0-9]{2}"
SEPARADORES = r"[./\-\s]"


def cnpj_limpo(cnpj: str | None) -> str:
    """Sem pontos, barra, hífen e espaços, e em maiúsculas."""
    return re.sub(SEPARADORES, "", cnpj or "").upper()


def _digito(base: str, pesos: list[int]) -> str:
    soma = sum((ord(caractere) - 48) * peso for caractere, peso in zip(base, pesos))
    resto = soma % 11
    return "0" if resto < 2 else str(11 - resto)


def _um_cnpj_valido(cnpj: str | None) -> bool:
    limpo = cnpj_limpo(cnpj)
    if not re.fullmatch(FORMATO_DO_CNPJ, limpo):
        return False
    # Todos os caracteres iguais ("00000000000000") passa na conta, mas não é CNPJ.
    if len(set(limpo)) == 1:
        return False
    primeiro = _digito(limpo[:12], PESOS_DO_PRIMEIRO_DIGITO)
    segundo = _digito(limpo[:12] + primeiro, PESOS_DO_SEGUNDO_DIGITO)
    return limpo[12:] == primeiro + segundo


def cnpj_valido(cnpjs: str | list[str]) -> bool | list[bool]:
    """Confere os dígitos verificadores. Aceita com ou sem pontuação, e com letras.

    Um texto devolve um bool; uma lista devolve uma lista de bools.
    """
    if isinstance(cnpjs, str) or cnpjs is None:
        return _um_cnpj_valido(cnpjs)
    return [_um_cnpj_valido(cnpj) for cnpj in cnpjs]


def _um_cnpj_formatado(cnpj: str | None) -> str | None:
    limpo = cnpj_limpo(cnpj)
    if not re.fullmatch(FORMATO_DO_CNPJ, limpo):
        return None
    return f"{limpo[:2]}.{limpo[2:5]}.{limpo[5:8]}/{limpo[8:12]}-{limpo[12:]}"


def cnpj_formatar(cnpjs: str | list[str]) -> str | None | list[str | None]:
    """00000000000191 vira 00.000.000/0001-91. O que não tem forma de CNPJ vira None.

    Não confere os dígitos (para isso, cnpj_valido).
    """
    if isinstance(cnpjs, str) or cnpjs is None:
        return _um_cnpj_formatado(cnpjs)
    return [_um_cnpj_formatado(cnpj) for cnpj in cnpjs]


NUMEROS = "0123456789"
LETRAS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
ORDEM_DA_MATRIZ = "0001"


def _um_cnpj_gerado(alfanumerico: bool) -> str:
    caracteres = NUMEROS + LETRAS if alfanumerico else NUMEROS
    raiz = "".join(random.choice(caracteres) for _ in range(8))
    return completar_digitos(raiz + ORDEM_DA_MATRIZ)


def cnpj_gerar(quantidade: int | None = None, alfanumerico: bool = False) -> str | list[str]:
    """CNPJs falsos com os dígitos certos, para teste: de matriz (0001) e sem pontuação.

    Sem quantidade, devolve um texto; com quantidade, uma lista. alfanumerico=True
    põe letras na raiz, como o CNPJ que a Receita dá desde julho de 2026. Um CNPJ
    gerado pode, por acaso, ser o de uma empresa de verdade: não use em nada que
    vá para fora. Para repetir os mesmos CNPJs, chame random.seed() antes.
    """
    if quantidade is None:
        return _um_cnpj_gerado(alfanumerico)
    return [_um_cnpj_gerado(alfanumerico) for _ in range(quantidade)]


def completar_digitos(base: str) -> str:
    """Os 12 primeiros caracteres mais os 2 dígitos certos (uso interno e nos testes)."""
    limpo = cnpj_limpo(base)[:12]
    primeiro = _digito(limpo, PESOS_DO_PRIMEIRO_DIGITO)
    return limpo + primeiro + _digito(limpo + primeiro, PESOS_DO_SEGUNDO_DIGITO)
