# frozen_string_literal: true

require "test_helper"

class URI::WhatwgParser::TestParserTest < Test::Unit::TestCase
  def test_utf8_percent_encode
    parser = URI::WhatwgParser.new
    assert_equal 'A', parser.utf8_percent_encode('A', [])
    assert_equal '%0A', parser.utf8_percent_encode("\n", ["\n"])
    assert_equal '%E3%81%82', parser.utf8_percent_encode('あ', [])
    assert_equal "%E2%89%A1", parser.utf8_percent_encode("≡", URI::WhatwgParser::USERINFO_PERCENT_ENCODE_SET)
    assert_equal "%E2%80%BD", parser.utf8_percent_encode("‽", URI::WhatwgParser::USERINFO_PERCENT_ENCODE_SET)
    assert_equal "~", parser.utf8_percent_encode("~", URI::WhatwgParser::C0_CONTROL_PERCENT_ENCODE_SET)
  end

  def test_utf8_percent_encode_string
    parser = URI::WhatwgParser.new
    assert_equal "Say%20what%E2%80%BD", parser.utf8_percent_encode_string("Say what‽", URI::WhatwgParser::USERINFO_PERCENT_ENCODE_SET)
  end

  def test_parse_ipv6_host_with_compression
    parser = URI::WhatwgParser.new
    assert_equal "[1:0:2:3:4:5:6:7]", parser.parse("https://[1::2:3:4:5:6:7]/").host
    assert_equal "[1:2:3:4:5:6:0:7]", parser.parse("https://[1:2:3:4:5:6::7]/").host
    assert_equal "[1:2:3:4:5:0:102:304]", parser.parse("https://[1:2:3:4:5::1.2.3.4]/").host

    ["https://[::1:2:3:4:5:6:7:8]/", "https://[1:2:3:4:5:6:7::8]/", "https://[1:2:3:4:5:6::1.2.3.4]/"].each do |url|
      assert_raise(URI::WhatwgParser::ParseError) { parser.parse(url) }
    end
  end

  def test_parse_ipv6_host_with_trailing_colon
    parser = URI::WhatwgParser.new
    ["https://[1:2:3:4:5:6:7:8:]/", "https://[::11:1:]/", "https://[1::2:]/", "https://[1:]/"].each do |url|
      assert_raise(URI::WhatwgParser::ParseError) { parser.parse(url) }
    end

    assert_equal "[1::]", parser.parse("https://[1::]/").host
    assert_equal "[1:2:3:4:5:6::]", parser.parse("https://[1:2:3:4:5:6::]/").host
  end

  def test_parse_ipv4_number_rejects_non_digit_characters
    parser = URI::WhatwgParser.new
    ["http://+1.2.3.4/", "http://1_0.0.0.1/", "http://-1.2.3.4/", "http://0x0x1.2/"].each do |url|
      assert_raise(URI::WhatwgParser::ParseError) { parser.parse(url) }
    end
  end

  def test_ascii_domain_is_only_lowercased
    {
      "http://xn--!/" => "http://xn--!/",
      "http://XN--LS8H=/" => "http://xn--ls8h=/",
    }.each do |input, href|
      assert_equal href, URI::WhatwgParser.new.parse(input).to_s
    end
  end

  def test_invalid_punycode_raises_parse_error
    ["http://xn--%</", "http://\u00e9.xn--!/"].each do |input|
      assert_raise(URI::WhatwgParser::ParseError, input) { URI::WhatwgParser.new.parse(input) }
    end
  end

  def test_opaque_path
    base = "data:text/plain,a b"
    assert_equal "data:text/plain,a b%20?q", URI::WhatwgParser.new.parse("#{base} ?q").to_s
    assert_equal "#{base}#f", URI::WhatwgParser.new.join(base, "#f").to_s
  end

  def test_mailto_headers
    {
      "mailto:a@example.com?subject=hi&cc=b@example.com" => [["subject", "hi"], ["cc", "b@example.com"]],
      "mailto:a@example.com?subject=hi#f" => [["subject", "hi"]],
      "mailto:?to=a@example.com" => [["to", "a@example.com"]],
      "mailto:a@example.com" => [],
    }.each do |input, headers|
      uri = URI::WhatwgParser.new.parse(input)
      assert_equal input, uri.to_s
      assert_equal headers, uri.headers
    end

    uri = URI::WhatwgParser.new.parse("mailto:a@example.com?subject=hi")
    uri.query = "subject=yo"
    assert_equal "mailto:a@example.com?subject=yo", uri.to_s
    assert_equal [["subject", "yo"]], uri.headers

    uri.headers = "cc=b@example.com"
    assert_equal "mailto:a@example.com?cc=b@example.com", uri.to_s
    assert_equal "cc=b@example.com", uri.query

    uri.query = nil
    assert_equal "mailto:a@example.com", uri.to_s
    assert_empty uri.headers
  end
end
