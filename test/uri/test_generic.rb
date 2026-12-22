# frozen_string_literal: true

require "test_helper"

class URI::TestGenericTest < Test::Unit::TestCase
  def test_parse
    uri = URI.parse("http://john.doe@foo.com/posts?id=30&limit=5#time=1305298413")
    assert_equal "http", uri.scheme
    assert_equal "foo.com", uri.host
    assert_equal 80, uri.port
    assert_equal "/posts", uri.path
    assert_equal "id=30&limit=5", uri.query
    assert_equal "time=1305298413", uri.fragment
    assert_equal "john.doe", uri.userinfo

    uri = URI.parse("mailto:example@example.com")
    assert_equal "mailto", uri.scheme
    assert_equal "example@example.com", uri.to

    uri = URI.parse("nonsense:///test")
    assert_equal "nonsense:///test", uri.to_s
    assert_equal "nonsense", uri.scheme
    assert_equal "/test", uri.path

    assert_raise(URI::WhatwgParser::ParseError) do
      URI.parse(nil)
    end

    uri = URI::DEFAULT_PARSER.parse(nil, base: "http://example.com/a?b#c")
    assert_equal "http://example.com/a?b", uri.to_s

    assert_raise(URI::WhatwgParser::ParseError) do
      URI.parse("http://a/\xFF".dup.force_encoding(Encoding::UTF_8))
    end

    uri = URI.parse("http://a/\xFF".b)
    assert_equal "http://a/%FF", uri.to_s

    uri = URI.parse("file://localhost/")
    assert_equal "file:///", uri.to_s

    uri = URI.parse("https://example.net/abc/../")
    assert_equal "https://example.net/", uri.to_s

    uri = URI.parse("http://example.net/\\a\\%2E\\b\\%2e.\\c")
    assert_equal "http://example.net//a/c", uri.to_s

    uri = URI.parse("file://monkey/\\")
    assert_equal "file://monkey//", uri.to_s

    uri = URI.parse("web+demo:/.//not-a-host/")
    assert_equal "web+demo:/.//not-a-host/", uri.to_s

    uri = URI::Generic.new(nil, nil, nil, nil, nil, "/x", nil, nil, nil)
    assert_equal "/x", uri.to_s

    uri = URI.parse("postgres:db")
    assert_equal "db", uri.opaque
    assert_equal "postgres:db", uri.to_s

    uri = URI.parse("postgres:///foo")
    assert_nil uri.opaque
    assert_equal "postgres:///foo", uri.to_s
  end

  def test_join
    uri = URI.join("http://www.ruby-lang.org/")
    assert_equal uri.to_s, "http://www.ruby-lang.org/"

    uri = URI.join("http://www.ruby-lang.org/", "/ja/man-1.6/")
    assert_equal uri.to_s, "http://www.ruby-lang.org/ja/man-1.6/"

    uri = URI.join("http://www.ruby-lang.org/", "/ja/man-1.6/", "b")
    assert_equal uri.to_s, "http://www.ruby-lang.org/ja/man-1.6/b"

    uri = URI.join(URI("http://a/b"))
    assert_equal uri.to_s, "http://a/b"

    uri = URI.join(URI("http://www.ruby-lang.org/"), "/ja/man-1.6/")
    assert_equal uri.to_s, "http://www.ruby-lang.org/ja/man-1.6/"
  end

  def test_route_to
    uri = URI.parse('http://my.example.com')
    assert_equal "main.rbx?page=1", uri.route_to("http://my.example.com/main.rbx?page=1").to_s
    assert_raise ArgumentError do
      uri.route_to(1)
    end
  end

  def test_merge
    uri = URI.parse("http://foo")
    assert_equal "http://foo/bar", uri.merge("/bar").to_s

    uri = URI.parse("http://foo")
    assert_equal "http://bar/", uri.merge("http://bar").to_s

    uri = URI.parse("http://foo") + "a.html"
    assert_equal "http://foo/a.html", uri.to_s
  end

  def test_split
    result = URI.split("https://john.doe@www.example.com:123/forum/questions/?tag=networking&order=newest#top")
    assert_equal "https", result[0]
    assert_equal "john.doe", result[1]
    assert_equal "www.example.com", result[2]
    assert_equal 123, result[3]
    assert_nil result[4]
    assert_equal "/forum/questions/", result[5]
    assert_nil result[6]
    assert_equal "tag=networking&order=newest", result[7]
    assert_equal "top", result[8]

    result = URI.split("http://john.doe@www.example.com:123/forum/questions/?tag=networking&order=newest#top")
    assert_equal "http", result[0]
  end

  def test_setters
    uri = URI.parse("http://example.com")

    uri.scheme = "https"
    assert_equal "https", uri.scheme
    uri.user = "john.doe"
    assert_equal "john.doe", uri.user
    uri.user = "ユーザ"
    assert_equal "%E3%83%A6%E3%83%BC%E3%82%B6", uri.user
    uri.password = "パスワード"
    assert_equal "%E3%83%91%E3%82%B9%E3%83%AF%E3%83%BC%E3%83%89", uri.password
    uri.host = "www.example.com"
    assert_equal "www.example.com", uri.host
    uri.port = 8443
    assert_equal 8443, uri.port
    uri.path = "/index.html"
    assert_equal "/index.html", uri.path

    assert_raise(URI::InvalidURIError) do
      uri.opaque = "a"
    end
  end

  def test_build
    uri = URI::HTTP.build(host: "www.example.com")
    assert_equal "http://www.example.com", uri.to_s

    uri = URI::HTTP.build(host: "www.example.com", path: "/index.html", query: "id=10")
    assert_equal "http://www.example.com/index.html?id=10", uri.to_s

    # Test all possible arguments
    uri = URI::HTTP.build(
      scheme: "http",
      host: "www.example.com",
      port: 8080,
      path: "/foo/bar",
      query: "x=1&y=2",
      fragment: "frag",
      userinfo: "user:pass"
    )
    assert_equal "http://user:pass@www.example.com:8080/foo/bar?x=1&y=2#frag", uri.to_s

    uri.scheme = "https"
    assert_equal "https", uri.scheme
  end

  def test_ractor
    assert_ractor(<<~RUBY, require: "uri/whatwg_parser")
      r = Ractor.new { URI.parse("https://ruby-lang.org/foo?a=1#b").to_s }
      assert_equal("https://ruby-lang.org/foo?a=1#b", r.value)
    RUBY
  end

  def test_parse_relative_reference_without_base
    {
      "/abc" => { path: "/abc" },
      "abc" => { path: "abc" },
      "?q=1" => { path: "", query: "q=1" },
      "#frag" => { path: "", fragment: "frag" },
      "//host/path" => { host: "host", path: "/path" },
      "../a/b?x#y" => { path: "../a/b", query: "x", fragment: "y" }
    }.each do |input, expected|
      uri = URI.parse(input)
      assert_instance_of URI::Generic, uri, input
      assert_equal URI::RFC3986_PARSER.parse(input), uri, input
      assert_equal input, uri.to_s
      assert_nil uri.scheme, input
      assert_equal expected[:host], uri.host, input
      assert_equal expected[:path], uri.path, input
      assert_equal expected[:query], uri.query, input
      assert_equal expected[:fragment], uri.fragment, input
      assert_equal URI::RFC3986_PARSER.split(input), URI.split(input), input
    end
  end

  def test_parse_relative_reference_error_matches_stdlib
    assert_raise(URI::InvalidURIError) { URI.parse("1:foo") }
    assert_raise(URI::WhatwgParser::ParseError) { URI.parse(nil) }
  end

  def test_parse_with_scheme_or_base_follows_the_url_standard
    assert_instance_of URI::HTTP, URI.parse("http://example.com/a/../b")
    assert_equal "http://example.com/b", URI.parse("http://example.com/a/../b").to_s
    assert_equal "http://a/%C3%A4", URI.parse(" http://a/\u00e4").to_s
    assert_raise(URI::WhatwgParser::ParseError) { URI.parse("http://") }
    assert_raise(URI::WhatwgParser::ParseError) { URI.parse("http://a b/") }

    assert_equal "http://example.com/abc", URI::DEFAULT_PARSER.parse("/abc", base: "http://example.com/x/y").to_s
    assert_equal "http://example.com/x/abc", URI.join("http://example.com/x/y", "abc").to_s
    assert_raise(URI::WhatwgParser::ParseError) { URI::WhatwgParser.new.split("/abc", base: "mailto:a@example.com") }
  end

  def test_default_parser_delegates_stdlib_parser_api
    EnvUtil.suppress_warning do
      parser = URI::DEFAULT_PARSER
      rfc2396 = URI::RFC2396_PARSER

      assert_equal "a b/c", parser.unescape("a%20b%2Fc")
      assert_equal rfc2396.unescape("%E3%81%82"), parser.unescape("%E3%81%82")
      assert_equal "a%20b", parser.escape("a b")
      assert_equal "a%2Fb", parser.escape("a/b", /\//)

      assert_equal rfc2396.make_regexp, parser.make_regexp
      assert_equal rfc2396.make_regexp(["http"]), parser.make_regexp(["http"])
      assert_match parser.make_regexp(["http"]), "see http://example.com/a"
      assert_no_match parser.make_regexp(["http"]), "see ftp://example.com/a"

      text = "a http://example.com/x b ftp://example.org/ c"
      assert_equal ["http://example.com/x", "ftp://example.org/"], parser.extract(text)
      assert_equal ["ftp://example.org/"], parser.extract(text, ["ftp"])
      yielded = []
      parser.extract(text) { |uri| yielded << uri }
      assert_equal ["http://example.com/x", "ftp://example.org/"], yielded
    end
  end

  def test_stdlib_parser_api_warns_when_verbose
    calls = { escape: "a b", unescape: "a%20b", make_regexp: ["http"], extract: "http://example.com/" }

    calls.each do |name, arg|
      message = "URI::WhatwgParser##{name} is obsolete. Use URI::RFC2396_PARSER.#{name} explicitly."
      # The location prefix pins `uplevel`: the warning points at the caller.
      assert_warning(/\A#{Regexp.escape(__FILE__)}:\d+: warning: #{Regexp.escape(message)}\n\z/) do
        URI::DEFAULT_PARSER.public_send(name, arg)
      end
      assert_warn("") { URI::DEFAULT_PARSER.public_send(name, arg) }
    end
  end

  def test_component_setters_and_build_do_not_need_parser_regexp
    uri = URI("https://a.example")
    assert_instance_of URI::WhatwgParser, uri.parser
    uri.host = "b.example"
    assert_equal "https://b.example/", uri.to_s

    uri = URI::HTTP.build(host: "a.example", path: "/x", query: "q=1")
    assert_equal "http://a.example/x?q=1", uri.to_s
  end

  def test_ftp_keeps_path_as_is
    [
      "ftp://a/",
      "ftp://a/b",
      "ftp://a//",
      "ftp://a//b",
      "ftp://a///b",
      "ftp://a/%2Fb",
      "ftp://a/%2F/b",
      "ftp://a//b;type=i",
      "ftp://a/%2Fb;type=i",
      "ftp://a//b;type=i?q#f",
    ].each do |url|
      assert_equal url, URI.parse(url).to_s
    end

    assert_equal "ftp://a//#", URI.parse("ftp://a:21/\\.\\#").to_s
    assert_equal "ftp://a//c", URI.join("ftp://a//b", "c").to_s
    assert_equal "ftp://a//c", URI.join("ftp://a/b", ".//c").to_s
  end

  def test_ftp_path_and_typecode
    { "ftp://a/b;type=i" => "b", "ftp://a//b;type=i" => "/b", "ftp://a/%2Fb;type=i" => "/b" }.each do |url, path|
      uri = URI.parse(url)
      assert_equal path, uri.path
      assert_equal "i", uri.typecode

      uri.typecode = "a"
      assert_equal url.sub("type=i", "type=a"), uri.to_s
    end

    assert_equal "ftp://a/%2Fb;type=i", URI::FTP.build(host: "a", path: "/b", typecode: "i").to_s
  end
end
