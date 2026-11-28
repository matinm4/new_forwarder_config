"""Interactive helper to generate a Telethon StringSession locally."""

from telethon.sync import TelegramClient
from telethon.sessions import StringSession


def main() -> None:
    print("=== Telethon Session String Generator ===")
    api_id = int(input("Enter your TELEGRAM_API_ID: ").strip())
    api_hash = input("Enter your TELEGRAM_API_HASH: ").strip()

    with TelegramClient(StringSession(), api_id, api_hash) as client:
        session_string = client.session.save()
        print("\nYour TELEGRAM_SESSION_STRING (keep it secret!):\n")
        print(session_string)
        print("\nAdd API_ID, API_HASH, and this string to your GitHub Repository Secrets.")


if __name__ == "__main__":
    main()
