# ``Multipart``

Build `multipart/form-data` bodies that are always well formed.

## Overview

Append parts to a ``MultipartForm``, then call ``MultipartForm/finish()``. The ``MultipartBody`` it returns holds the
bytes and the matching `Content-Type` header for any HTTP client.

The type system rules out the usual mistakes. A body can't miss its closing boundary, a part can't be added after it, and
a file name can't inject a header.

The whole body is built in memory. To send files too large for that, use a streaming upload instead.

## Topics

### Examples

- <doc:Situations>

### Building a form

- ``MultipartForm``
- ``ContentType``

### Sending it

- ``MultipartBody``
