"""Small HTML pieces shared by the admin lists and forms (styles live in admin/base_site.html)."""
from decimal import Decimal

from django.utils.html import format_html, format_html_join


def initials(name):
    parts = [p for p in str(name or "").split() if p[:1].isalpha()]
    return "".join(p[0] for p in parts[:2]).upper() or "#"


def person(user, sub=None, size=""):
    """Avatar + name, with a quiet second line (phone by default)."""
    if user is None:
        return "–"
    name = user.display_name
    if sub is None:
        sub = user.phone if user.phone and user.phone != name else (user.email or "")
    photo = getattr(user, "photo_url", "")
    avatar = (format_html('<span class="mr-av {}" style="background-image:url(\'{}\')"></span>', size, photo) if photo
              else format_html('<span class="mr-av {}">{}</span>', size, initials(name)))
    return format_html('<span class="mr-person">{}<span><b>{}</b><small>{}</small></span></span>', avatar, name, sub)


def pill(kind, label):
    return format_html('<span class="pill {}">{}</span>', kind, label)


def naira(value, signed=False):
    value = Decimal(value or 0)
    if not signed:
        return f"₦{value:,.0f}"
    sign = "+" if value > 0 else "−" if value < 0 else ""
    return f"{sign}₦{abs(value):,.0f}"


def money(value):
    return format_html('<b class="mr-num">{}</b>', naira(value))


def signed_money(value):
    value = Decimal(value or 0)
    return format_html('<b class="mr-num {}">{}</b>', "pos" if value > 0 else "neg" if value < 0 else "", naira(value, True))


def stack(main, sub):
    return format_html('{}<span class="mr-cell-sub">{}</span>', main, sub)


def mini_table(headers, rows):
    """A compact read-only table for change forms. rows are lists of (already safe) cells."""
    head = format_html_join("", "<th>{}</th>", ((h,) for h in headers))
    body = format_html_join("", "<tr>{}</tr>", (
        (format_html_join("", "<td>{}</td>", ((c,) for c in row)),) for row in rows
    ))
    return format_html('<table class="mr-mini"><thead><tr>{}</tr></thead><tbody>{}</tbody></table>', head, body)
