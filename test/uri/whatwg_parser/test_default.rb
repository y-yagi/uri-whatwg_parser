# frozen_string_literal: true

require "test_helper"

class URI::WhatwgParser::TestDefault < Test::Unit::TestCase
  LIB = File.expand_path("../../../lib", __dir__)

  def test_whatwg_parser_does_not_replace_default_parser
    assert_separately(["-I#{LIB}"], <<~RUBY)
      require "uri/whatwg_parser"

      assert_same URI::RFC3986_PARSER, URI::DEFAULT_PARSER
      assert_same URI::RFC3986_PARSER, URI::PARSER
      assert_equal "http://example.com/a/../b", URI.parse("http://example.com/a/../b").to_s
      assert_equal "", URI.parse("https://:443").host

      uri = URI::RFC2396_PARSER.parse("http://example.com/")
      assert_same URI::RFC2396_PARSER, uri.parser
      assert_raise(URI::InvalidComponentError) { uri.host = "a_b" }

      uri = URI::WHATWG_PARSER.parse("http://日本語.jp/a/../b")
      assert_equal "http://xn--wgv71a119e.jp/b", uri.to_s
      assert_same URI::WHATWG_PARSER, uri.parser
      assert_equal "http://xn--wgv71a119e.jp/%C3%A9", uri.merge("é").to_s
      assert_raise(URI::WhatwgParser::ParseError) { URI::WHATWG_PARSER.parse("https://:443") }
    RUBY
  end

  def test_default_replaces_default_parser
    assert_separately(["-I#{LIB}"], <<~RUBY)
      require "uri/whatwg_parser/default"

      assert_same URI::WHATWG_PARSER, URI::DEFAULT_PARSER
      assert_same URI::WHATWG_PARSER, URI::PARSER
      assert_equal "http://example.com/b", URI.parse("http://example.com/a/../b").to_s
      assert_raise(URI::WhatwgParser::ParseError) { URI.parse("https://:443") }
    RUBY
  end
end
