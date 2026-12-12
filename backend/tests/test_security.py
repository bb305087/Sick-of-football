import asyncio

from app.security import hash_password, verify_password


def test_passwords_are_stored_as_argon2id_hashes() -> None:
    password = "Strong-password-for-test-42!"

    password_hash = asyncio.run(hash_password(password))

    assert password_hash.startswith("$argon2id$")
    assert password not in password_hash
    assert asyncio.run(verify_password(password_hash, password))
    assert not asyncio.run(verify_password(password_hash, "wrong-password"))


def test_league_url_must_be_https_on_allowlisted_host() -> None:
    import pytest
    from pydantic import ValidationError
    from app.schemas.v1 import ClubUpdate

    assert ClubUpdate(league_url="https://www.laczynaspilke.pl/tabela").league_url
    assert ClubUpdate(league_url="").league_url is None
    for bad in ("http://laczynaspilke.pl/", "https://laczynaspilke.pl.evil.com/",
                "https://user@laczynaspilke.pl/", "javascript:alert(1)"):
        with pytest.raises(ValidationError):
            ClubUpdate(league_url=bad)
