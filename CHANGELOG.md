## Unreleased

* Fix deviations from the URL Standard in hosts, `mailto:` and setters
* Fix `hostname=` to follow the URL Standard for a value that contains `:`. An IPv6 address without brackets is still accepted
* Fix `path=` to set `""` instead of `nil` when an empty path is given to a URL with a non-special scheme
* Fix setters after `scheme=` changes a `file` URL to another scheme. `user=`, `password=` and `port=` were ignored, and `host=` dropped the port and changed `localhost` to an empty host

## 0.5.0

* **Breaking:** `require "uri/whatwg_parser"` no longer replaces `URI::DEFAULT_PARSER`, so `URI.parse` keeps the `uri` gem behavior. To replace it as before, require `uri/whatwg_parser/default`. In a Gemfile, use `gem "uri-whatwg_parser", require: "uri/whatwg_parser/default"`
* Fix `URI::FTP#to_s` to keep a path that starts with `//` instead of changing it to `/%2F`
* Fix `URI::FTP#path=` to follow the URL Standard. `uri.path = "/x"` now sets `/x`, not `/%2Fx`
* Fix URIs created with `URI::RFC2396_PARSER` to keep that parser instead of switching to `URI::RFC3986_PARSER`

## 0.4.0

* Support Ractor
* Fix `URI.join` to accept a single URI object argument
* Correctly handle a default port
* Fall back to `URI::RFC3986_PARSER` for input that has no scheme and no base, so `URI.parse("/abc")` returns a `URI::Generic` like the `uri` gem does
* Add `escape`, `unescape`, `make_regexp` and `extract` to the parser, delegating to `URI::RFC2396_PARSER`, so callers of `URI::DEFAULT_PARSER` that use them don't raise `NoMethodError`. Like `URI::RFC3986_PARSER`, they warn when `$VERBOSE` is true
* Fix parsing a host that mixes percent-encoded UTF-8 and raw non-ASCII characters

## 0.3.3

* Fix parsing an IPv4 address embedded in an IPv6 address with leading zeroes and non-decimal numbers
* Fix parsing an IPv6 address to reject a trailing `:`

## 0.3.2

* Fix domain-to-ASCII process on host parsing to follow the latest spec

## 0.3.1

* Fix a bug of parsing Windows drive letter
* Correctly set a password when a username is nil
* Fix setter methods behavior with `URI object created by `build` method

## 0.3.0

* Fix several incorrect parsing processes
* Fix serialize URL

## 0.2.1

* Improve the performance of `parse`

## 0.2.0

* Fix setter methods compliant with WHATWG URL Living Standard
* Fix several incorrect parsing processes

## 0.1.8

* Support `.build` method
* Support setter methods

## 0.1.7

* Allow to call `URI.split` multiple times
* Fix parsing a username without a password
* Support `#merge` method

## 0.1.6

* Fix `opaque` part parsing
* Correctly join multiple paths

## 0.1.5

* Remove `ipaddr` dependency

## 0.1.4

* Support passing `encoding` option

## 0.1.3

* Improve performance of parsing

## 0.1.2

* Correctly compress IPv6 host

## 0.1.1

* Support `base` option

## 0.1.0

* Initial release
