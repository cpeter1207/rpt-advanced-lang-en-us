# SPDX-License-Identifier: GPL-2.0-or-later
"""Exercise the prebuilt catalog v1 API with only the candidate English bytes."""

import ctypes as c
import json
import os
import sys
from contextlib import contextmanager
from pathlib import Path


# Layouts and compatibility checks follow rptadvmedia_catalog.h and catalog_smoke.c.
class Text(c.Structure):
    _fields_ = [("data", c.c_void_p), ("length", c.c_size_t)]


def text(data):
    if data is None:
        return Text()
    return Text(c.cast(c.create_string_buffer(data), c.c_void_p), len(data))


class Forms(c.Structure):
    _fields_ = [("text", Text), ("tts", Text), ("morse", Text)]


class Argument(c.Structure):
    _fields_ = [
        ("name", Text),
        ("kind", c.c_uint32),
        ("number", c.c_double),
        ("forms", Forms),
    ]


Handle = c.c_void_p
Sink = c.CFUNCTYPE(None, c.c_void_p, Forms)
Prepare = c.CFUNCTYPE(c.c_int32, Text, Text, Text, c.POINTER(Handle))
Format = c.CFUNCTYPE(
    c.c_int32, Handle, Text, c.POINTER(Argument), c.c_size_t, Sink, c.c_void_p
)


class CatalogAPI(c.Structure):
    _fields_ = [
        ("size", c.c_uint32),
        ("version", c.c_uint32),
        ("capability", c.c_uint8 * 16),
        ("capture", c.c_void_p),
        ("release", c.c_void_p),
        ("prepare", c.c_void_p),
        ("from_sources", Prepare),
        ("destroy", c.CFUNCTYPE(None, Handle)),
        ("inspect", c.c_void_p),
        ("warning", c.c_void_p),
        ("format", Format),
        ("format_bounded_attributes", Format),
    ]


def descriptor(library):
    get = library.rptadv_media_catalog_descriptor_v1
    get.argtypes = []
    get.restype = c.POINTER(c.c_uint32)
    pointer = get()
    if not pointer or pointer[0] < c.sizeof(CatalogAPI):
        raise RuntimeError("Missing or truncated catalog table")
    api = c.cast(pointer, c.POINTER(CatalogAPI)).contents
    if (
        api.version != 1
        or bytes(api.capability) != b"rptadv.catalog\0\0"
        or not all(getattr(api, name) for name, _ in api._fields_[3:])
    ):
        raise RuntimeError("Incompatible catalog v1 provider")
    return api


@contextmanager
def prepare(api, english, locale=b"en-US", overlay=None):
    handle = Handle()
    status = api.from_sources(
        text(locale), text(english), text(overlay), c.byref(handle)
    )
    if status == -2:  # RPTADV_CATALOG_INVALID_ENGLISH
        raise ValueError("Invalid or incomplete v1 English catalog")
    if status or not handle:
        raise RuntimeError(f"Catalog preparation failed ({status})")
    try:
        yield handle
    finally:
        api.destroy(handle)


def render(api, handle, message=b"no-links", argument=None):
    result = []

    @Sink
    def copy(_, forms):
        # All borrowed spans expire when this callback returns.
        result.append(
            tuple(
                c.string_at(f.data, f.length)
                for f in (forms.text, forms.tts, forms.morse)
            )
        )

    args = None if argument is None else c.byref(argument)
    status = api.format(handle, text(message), args, int(args is not None), copy, None)
    if status in (-3, -4):  # RPTADV_CATALOG_INVALID_MESSAGE, RPTADV_CATALOG_TOO_LONG
        raise ValueError(f"Invalid rendering of {message!r}")
    if status or len(result) != 1:
        raise RuntimeError(f"Expected exactly one rendering of {message!r} ({status})")
    return result[0]


def validate(api, english):
    with prepare(api, english) as handle:
        peer = b"506316"
        forms = Forms(text(peer), text(peer), text(peer))
        argument = Argument(text(b"peer"), 1, 0, forms)  # RPTADV_CATALOG_FORMS
        if not all(
            peer in form
            for form in render(api, handle, b"peer-connected-local", argument)
        ):
            raise ValueError("Missing peer argument in a rendered form")
        baseline = render(api, handle)

    for overlay in (None, b"!!!"):
        with prepare(api, english, b"fr-CA", overlay) as handle:
            if render(api, handle) != baseline:
                raise ValueError(
                    "Missing or invalid translation did not fall back to English"
                )
    partial = b"no-links =\n    .text = Test overlay\n"
    with prepare(api, english, b"fr-CA", partial) as handle:
        if render(api, handle) != (b"Test overlay", baseline[1], baseline[2]):
            raise ValueError("Partial translation did not fall back per form")
    return baseline


if __name__ == "__main__":
    library = c.CDLL(sys.argv[2])
    api = descriptor(library)
    try:
        display, speech, morse = validate(api, Path(sys.argv[1]).read_bytes())
    except (FileNotFoundError, ValueError) as error:
        print(error, file=sys.stderr)
        sys.exit(os.EX_DATAERR)
    print(
        json.dumps(
            {"text": display.decode(), "tts": speech.decode(), "morse": morse.decode()}
        )
    )
