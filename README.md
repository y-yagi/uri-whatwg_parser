# URI::WhatwgParser
Ruby implementation of the [WHATWG URL Living Standard](https://url.spec.whatwg.org/).

The latest revision that this package implements of the standard is [8 December 2026](https://url.spec.whatwg.org/commit-snapshots/a08ef586d5425254f5555838ab91ef80445b5843/)

## Installation

```bash
gem install uri-whatwg_parser
```

## Usage

This gem is compatible with [`uri`](https://github.com/ruby/uri) gem and automatically switches parser's behavior. So users don't need to set up.

```ruby
require "uri/whatwg_parser"

URI.parse("http://日本語.jp")
# => #<URI::HTTP http://xn--wgv71a119e.jp>
```

### Using the parser without the global install

`require "uri/whatwg_parser"` replaces `URI::DEFAULT_PARSER`, so every library that calls `URI.parse` follows the URL Standard. That can break libraries that rely on the `uri` gem's more lenient parsing. For example, `URI.parse("https://:443")` (an `Alt-Svc` origin) raises, because the Standard rejects an empty host for special schemes.

To load the parser without changing `URI.parse`, require `uri/whatwg_parser/core` and call the parser explicitly:

```ruby
require "uri/whatwg_parser/core"

URI.parse("https://:443")
# => #<URI::HTTPS https://:443>  (uri gem behavior, unchanged)

URI::WHATWG_PARSER.parse("http://日本語.jp")
# => #<URI::HTTP http://xn--wgv71a119e.jp/>
```

### Relative references

The URL Standard can't parse input that has neither a scheme nor a base URL, such as `"/abc"`, `"?q=1"`, `"//host/path"` or `""`. This gem parses such input with `URI::RFC3986_PARSER`, so the result is the same as the `uri` gem.

```ruby
URI.parse("/abc")
# => #<URI::Generic /abc>
```

This means that, for such input:

- Invalid input raises `URI::InvalidURIError`, not `URI::WhatwgParser::ParseError`. To rescue both, use `URI::Error`.
- Non-ASCII characters and leading or trailing spaces are not accepted. `URI.parse("/ä")` raises an error, while `URI.parse("http://example.com/ä")` doesn't.
- Setters and `merge` on the returned object behave the same as in the `uri` gem.

Input with a scheme, and relative input resolved against a base URL (e.g. `URI.join("http://example.com", "/ä")`), is parsed according to the URL Standard.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake test` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and the created tag, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/y-yagi/uri-whatwg_parser.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
