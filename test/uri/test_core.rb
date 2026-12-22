# frozen_string_literal: true

require "test_helper"

class URI::TestCoreTest < Test::Unit::TestCase
  LIB = File.expand_path("../../lib", __dir__)

  def test_core_does_not_replace_the_default_parser
    assert_separately(["-I#{LIB}"], <<~RUBY)
      require "uri/whatwg_parser/core"

      assert_same URI::RFC3986_PARSER, URI::DEFAULT_PARSER
      assert_same URI::RFC3986_PARSER, URI::PARSER
      assert_kind_of URI::WhatwgParser, URI::WHATWG_PARSER
    RUBY
  end

  def test_core_keeps_uri_parse_on_the_uri_gem_behavior
    assert_separately(["-I#{LIB}"], <<~RUBY)
      require "uri/whatwg_parser/core"

      uri = URI.parse("https://:443")
      assert_equal "", uri.host
      assert_equal 443, uri.port
      assert_equal "http://example.com/a/../b", URI.parse("http://example.com/a/../b").to_s
    RUBY
  end

  def test_core_parses_with_the_url_standard_when_asked
    assert_separately(["-I#{LIB}"], <<~RUBY)
      require "uri/whatwg_parser/core"

      assert_equal "http://example.com/b", URI::WHATWG_PARSER.parse("http://example.com/a/../b").to_s
      assert_equal "http://xn--wgv71a119e.jp/", URI::WHATWG_PARSER.parse("http://日本語.jp").to_s
      assert_raise(URI::WhatwgParser::ParseError) { URI::WHATWG_PARSER.parse("https://:443") }
    RUBY
  end

  def test_requiring_the_gem_still_installs_the_parser_globally
    assert_separately(["-I#{LIB}"], <<~RUBY)
      require "uri/whatwg_parser"

      assert_same URI::WHATWG_PARSER, URI::DEFAULT_PARSER
      assert_raise(URI::WhatwgParser::ParseError) { URI.parse("https://:443") }
    RUBY
  end
end
