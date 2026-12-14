"""
Create a synthetic demo account with synthetic mood entries, for classes.

Run from the mood-tracker-api directory (so that it uses the same
database file as the server):

    SEED_PASSWORD='choose-one' python -m app.seed --email demo@example.com

or pass the password with --password (it is then visible in your shell
history), or leave both out to type it at a prompt. There is no default
password in the code.

Running the command again is safe:
    - an existing account is kept as it is (its password is NOT changed);
    - the synthetic entries are added only if the account has no entries.
Use --reset to set the password again, delete the account's entries and
its stored sync acknowledgements, and recreate the synthetic entries.

Every synthetic entry gets a new random client_id (UUID) and revision 1,
as if it had been created through POST /moods.

Every note below is invented. Never put real personal or health data here.
"""

import argparse
import getpass
import os
import sys
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone

from pydantic import ValidationError
from sqlalchemy.orm import Session

from app.auth import hash_password, verify_password
from app.database import Base, SessionLocal, engine
from app.models import (
    AppliedOperation,
    MoodEntry,
    OutdatedSchemaError,
    User,
    check_schema,
    new_client_id,
)
from app.schemas import UserCreate

# (hours before now, score, note). Invented data only.
SAMPLE_ENTRIES: list[tuple[int, int, str | None]] = [
    (2, 7, "Slept well and had coffee before the lecture."),
    (21, 5, "Long lab session, a bit tired afterwards."),
    (45, 8, "Lunch outside with friends from the project team."),
    (70, 3, "Two deadlines on the same day; went to bed late."),
    (94, 6, None),
    (118, 9, "Our sprint demo worked first time!"),
    (165, 4, "Rainy day, stayed in and read."),
    (215, 10, "Zażółć gęślą jaźń: a note with Polish letters, to test text display."),
]


class SeedError(Exception):
    """A problem the user can fix, e.g. a username that is already taken."""


@dataclass
class SeedResult:
    user_created: bool
    password_set: bool
    password_matches: bool
    entries_added: int
    entries_total: int


def seed(db: Session, email: str, password: str, username: str, reset: bool = False) -> SeedResult:
    """
    Create (or reuse) the demo account and its synthetic entries.

    Raises pydantic.ValidationError for an invalid email, username or
    password (the same rules as POST /auth/register), and SeedError if
    the username belongs to another account.
    """
    data = UserCreate(email=email, username=username, password=password)

    user = db.query(User).filter(User.email == data.email).first()
    user_created = password_set = False

    if user is None:
        if db.query(User).filter(User.username == data.username).first():
            raise SeedError(
                f"Username {data.username!r} belongs to another account; "
                "choose a different one with --username."
            )
        user = User(
            email=data.email,
            username=data.username,
            hashed_password=hash_password(data.password),
        )
        db.add(user)
        db.flush()  # assigns user.id
        user_created = password_set = True
    elif reset:
        user.hashed_password = hash_password(data.password)
        password_set = True
        db.query(MoodEntry).filter(MoodEntry.user_id == user.id).delete()
        # The acknowledgements describe entries that no longer exist. Without
        # them, an operation a phone sends again is applied again (and its
        # entry recreated) instead of being answered with a stale response.
        db.query(AppliedOperation).filter(AppliedOperation.user_id == user.id).delete()

    password_matches = password_set or verify_password(data.password, user.hashed_password)

    entries_added = 0
    if db.query(MoodEntry).filter(MoodEntry.user_id == user.id).count() == 0:
        now = datetime.now(timezone.utc).replace(second=0, microsecond=0)
        for hours_ago, score, note in SAMPLE_ENTRIES:
            db.add(MoodEntry(
                user_id=user.id,
                client_id=new_client_id(),
                revision=1,
                score=score,
                note=note,
                created_at=now - timedelta(hours=hours_ago),
            ))
            entries_added += 1

    db.commit()
    entries_total = db.query(MoodEntry).filter(MoodEntry.user_id == user.id).count()
    return SeedResult(user_created, password_set, password_matches, entries_added, entries_total)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="python -m app.seed",
        description="Create a synthetic demo account with synthetic mood entries.",
    )
    parser.add_argument(
        "--email", default=os.getenv("SEED_EMAIL"),
        help="Account email (or set SEED_EMAIL).",
    )
    parser.add_argument(
        "--username", default=os.getenv("SEED_USERNAME"),
        help="Display name (or set SEED_USERNAME); default: the part of the email before '@'.",
    )
    parser.add_argument(
        "--password", default=os.getenv("SEED_PASSWORD"),
        help="Account password (or set SEED_PASSWORD, or type it when asked).",
    )
    parser.add_argument(
        "--reset", action="store_true",
        help="Set the password again and replace the account's entries with the synthetic ones "
             "(also forgets the account's stored sync acknowledgements).",
    )
    args = parser.parse_args(argv)

    if not args.email:
        parser.error("give --email or set SEED_EMAIL")
    password = args.password
    if not password:
        if not sys.stdin.isatty():
            parser.error("give --password or set SEED_PASSWORD")
        password = getpass.getpass("Password for the demo account: ")
    username = args.username or args.email.split("@", 1)[0]

    try:
        check_schema(engine)
    except OutdatedSchemaError as exc:
        print(exc, file=sys.stderr)
        return 1
    Base.metadata.create_all(bind=engine)
    with SessionLocal() as db:
        try:
            result = seed(db, args.email, password, username, reset=args.reset)
        except ValidationError as exc:
            for error in exc.errors():
                field = ".".join(str(part) for part in error["loc"])
                print(f"Invalid {field}: {error['msg']}", file=sys.stderr)
            return 1
        except SeedError as exc:
            print(exc, file=sys.stderr)
            return 1

    if result.user_created:
        print(f"Created account {args.email} (username {username!r}).")
    elif result.password_set:
        print(f"Account {args.email} exists; password set again (--reset).")
    else:
        print(f"Account {args.email} already exists; kept unchanged.")
        if not result.password_matches:
            print(
                "Warning: the password you gave does NOT match the stored one. "
                "Use --reset to set it.",
                file=sys.stderr,
            )
    print(f"Synthetic entries added: {result.entries_added}; entries now: {result.entries_total}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
