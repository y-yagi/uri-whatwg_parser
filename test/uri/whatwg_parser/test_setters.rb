# frozen_string_literal: true

require "test_helper"
require "json"
require "set"

class URI::WhatwgParser::TestSetters < Test::Unit::TestCase
  SETTERS_TESTS_DATA = JSON.load_file("test/resources/setters_tests.json")

  setup do
    @parser = URI::WhatwgParser.new
  end

  def test_set_scheme
    SETTERS_TESTS_DATA["protocol"].each do |data|
      uri = @parser.parse(data["href"])
      (uri.scheme = data["new_value"]) rescue nil

      assert_equal data["expected"]["href"], uri.to_s, "href=#{data["expected"]["href"]}, new_value=#{data["new_value"]}"
      assert_equal data["expected"]["protocol"], "#{uri.scheme}:"
    end

    uri = @parser.parse("http://x/")
    uri.scheme = "file"
    assert_equal "file://x/", uri.to_s

    uri = @parser.parse("http://x:21/")
    uri.scheme = "https"
    assert_equal "https://x:21/", uri.to_s
  end

  def test_set_user
    SETTERS_TESTS_DATA["username"].each do |data|
      uri = @parser.parse(data["href"])
      (uri.user = data["new_value"]) rescue nil

      # NOTE: `uri` gem reset a password when a username is changed. So we can't check `href` here because a password may be differ.
      assert_equal data["expected"]["username"], uri.user.to_s
    end
  end

  def test_set_password
    SETTERS_TESTS_DATA["password"].each do |data|
      uri = @parser.parse(data["href"])
      (uri.password = data["new_value"]) rescue nil

      # NOTE: `uri` gem reset a username when a password is changed. So we can't check `href` here because a username may be differ.
      assert_equal data["expected"]["password"], uri.password.to_s
    end
  end

  def test_set_host
    skip_tests_by_comment = Set.new([
      "Port numbers are 16 bit integers, overflowing is an error. Hostname is still set, though.",
    ])

    SETTERS_TESTS_DATA["host"].each do |data|
      # FIXME: The exception is raised when a parse error occurs, but WHATWG URL Standard expects a partial update.
      next if skip_tests_by_comment.include?(data["comment"])

      uri = @parser.parse(data["href"])
      (uri.host = data["new_value"]) rescue nil

      assert_equal data["expected"]["href"], uri.to_s, "href=#{data["expected"]["href"]}, new_value=#{data["new_value"]}"
      if data["expected"]["port"].nil? || data["expected"]["port"].to_s.empty?
        assert_equal data["expected"]["host"], uri.host.to_s
      else
        assert_equal data["expected"]["host"], "#{uri.host}:#{uri.port}"
      end
    end
  end

  def test_set_hostname
    SETTERS_TESTS_DATA["hostname"].each do |data|
      uri = @parser.parse(data["href"])
      (uri.hostname = data["new_value"]) rescue nil

      message = "href=#{data["href"]}, new_value=#{data["new_value"]}"
      assert_equal data["expected"]["href"], uri.to_s, message if data["expected"]["href"]
      assert_equal data["expected"]["hostname"], uri.host.to_s, message if data["expected"]["hostname"]
    end
  end

  def test_set_hostname_with_colon
    [
      ["http://a/", "b/x:y", "http://b/"],
      ["http://a/", "[::1]/x", "http://[::1]/"],
      ["http://a:81/", "b?:", "http://b:81/"],
    ].each do |href, new_value, expected|
      uri = @parser.parse(href)
      uri.hostname = new_value
      assert_equal expected, uri.to_s, "href=#{href}, new_value=#{new_value}"
    end

    [
      ["http://a/", "b:80"],
      ["http://a/", "b:"],
      ["foo://a", "[::1]:80]"],
    ].each do |href, new_value|
      uri = @parser.parse(href)
      assert_raise(URI::WhatwgParser::ParseError) { uri.hostname = new_value }
      assert_equal href, uri.to_s, "href=#{href}, new_value=#{new_value}"
    end
  end

  # The URL Standard rejects this, but `URI::Generic#hostname=` supports it.
  def test_set_hostname_to_ipv6_address_without_brackets
    uri = @parser.parse("http://a:81/")
    uri.hostname = "::1"
    assert_equal "http://[::1]:81/", uri.to_s
    assert_equal "::1", uri.hostname

    uri.hostname = "::ffff:1.2.3.4"
    assert_equal "http://[::ffff:102:304]:81/", uri.to_s
  end

  def test_set_hostname_with_opaque
    uri = @parser.parse("mailto:user@example.com")
    assert_raise(URI::InvalidURIError) { uri.hostname = "a" }
    assert_equal "mailto:user@example.com", uri.to_s
  end

  def test_set_port
    SETTERS_TESTS_DATA["port"].each do |data|
      uri = @parser.parse(data["href"])
      (uri.port = data["new_value"]) rescue nil

      assert_equal data["expected"]["href"], uri.to_s, "href=#{data["expected"]["href"]}, new_value=#{data["new_value"]}" if data["expected"]["href"]
      assert_equal data["expected"]["port"], uri.port.to_s
    end
  end

  def test_set_path
    SETTERS_TESTS_DATA["pathname"].each do |data|
      uri = @parser.parse(data["href"])
      (uri.path = data["new_value"]) rescue nil
      assert_equal data["expected"]["href"], uri.to_s, "href=#{data["expected"]["href"]}, new_value=#{data["new_value"]}"
      assert_equal data["expected"]["pathname"], uri.path.to_s + uri.opaque.to_s
    end
  end

  def test_set_path_to_empty
    uri = @parser.parse("foo://h/x")
    uri.path = ""
    assert_equal "", uri.path
    assert_equal "foo://h", uri.to_s

    uri.path = "/y"
    assert_equal "foo://h/y", uri.to_s
  end

  def test_set_ftp_path
    {
      "x" => "ftp://a/x",
      "/x" => "ftp://a/x",
      "//x" => "ftp://a//x",
      "/%2Fx" => "ftp://a/%2Fx",
      "x/../y z" => "ftp://a/y%20z",
      "" => "ftp://a/",
    }.each do |new_value, href|
      uri = @parser.parse("ftp://a/b")
      uri.path = new_value
      assert_equal href, uri.to_s, "new_value=#{new_value}"
    end
  end

  def test_set_ftp_path_with_typecode
    uri = @parser.parse("ftp://a/b;type=i")
    uri.path = "/x"
    assert_equal "ftp://a/x;type=i", uri.to_s
    assert_equal "i", uri.typecode

    uri.path = "/y;type=a"
    assert_equal "ftp://a/y;type=a", uri.to_s
    assert_equal "y", uri.path
    assert_equal "a", uri.typecode
  end

  def test_set_query
    SETTERS_TESTS_DATA["search"].each do |data|
      uri = @parser.parse(data["href"])
      uri.query = data["new_value"]

      assert_equal data["expected"]["href"], uri.to_s, "href=#{data["expected"]["href"]}, new_value=#{data["new_value"]}"
      query = uri.query.to_s.empty? ? "" : "?#{uri.query}"
      assert_equal data["expected"]["search"], query, "href=#{data["expected"]["href"]}, new_value=#{data["new_value"]}"
    end
  end

  def test_set_fragment
    SETTERS_TESTS_DATA["hash"].each do |data|
      uri = @parser.parse(data["href"])
      uri.fragment = data["new_value"]

      assert_equal data["expected"]["href"], uri.to_s, "href=#{data["expected"]["href"]}, new_value=#{data["new_value"]}"
      fragment = uri.fragment.to_s.empty? ? "" : "##{uri.fragment}"
      assert_equal data["expected"]["hash"], fragment, "href=#{data["expected"]["href"]}, new_value=#{data["new_value"]}"
    end
  end

  def test_set_userinfo
    uri = @parser.parse("https://example.com")
    uri.userinfo = "user:pass"
    assert_equal "user", uri.user
    assert_equal "pass", uri.password
  end

  def test_set_userinfo_to_empty
    uri = @parser.parse("https://user:pass@example.com/")
    uri.userinfo = ""
    assert_equal "https://example.com/", uri.to_s

    uri = @parser.parse("https://user:pass@example.com/")
    uri.userinfo = "a"
    assert_equal "https://a@example.com/", uri.to_s
  end

  def test_set_password_href
    [
      ["http://h/", "p", "http://:p@h/"],
      ["http://u@h/", "p", "http://u:p@h/"],
      ["http://u:p@h/", "", "http://u@h/"],
      ["http://:p@h/", "", "http://h/"],
      ["http://h/", "", "http://h/"],
    ].each do |href, new_value, expected|
      uri = @parser.parse(href)
      uri.password = new_value
      assert_equal expected, uri.to_s, "href=#{href}, new_value=#{new_value}"
    end
  end

  def test_set_password_after_changing_file_scheme
    uri = @parser.parse("file://h/x")
    uri.scheme = "https"
    uri.password = "p"
    assert_equal "https://:p@h/x", uri.to_s
  end

  def test_set_user_and_userinfo_after_changing_file_scheme
    uri = @parser.parse("file://h/x")
    uri.scheme = "https"
    uri.user = "u"
    assert_equal "https://u@h/x", uri.to_s

    uri.userinfo = "a:b"
    assert_equal "https://a:b@h/x", uri.to_s
  end

  def test_set_port_after_changing_file_scheme
    uri = @parser.parse("file://h/x")
    uri.scheme = "https"
    assert_equal 443, uri.port
    assert_equal "https://h/x", uri.to_s

    uri.port = 8080
    assert_equal 8080, uri.port
    assert_equal "https://h:8080/x", uri.to_s

    uri.host = "a"
    assert_equal "https://a:8080/x", uri.to_s

    uri.scheme = "file"
    assert_equal "https://a:8080/x", uri.to_s
  end

  def test_set_host_after_changing_file_scheme
    uri = @parser.parse("file://h/x")
    uri.scheme = "https"
    uri.host = "localhost:81"
    assert_equal "https://localhost:81/x", uri.to_s

    uri.hostname = "a"
    uri.hostname = "localhost"
    assert_equal "https://localhost:81/x", uri.to_s
  end

  def test_setters_with_file_scheme
    uri = @parser.parse("file://h/x")
    assert_raise(URI::InvalidURIError) { uri.user = "u" }
    assert_raise(URI::InvalidURIError) { uri.password = "p" }
    assert_raise(URI::InvalidURIError) { uri.port = 80 }
    uri.host = "localhost"
    assert_equal "file:///x", uri.to_s
  end

  def test_set_scheme_changes_default_port
    uri = @parser.parse("http://h/")
    uri.scheme = "https"
    assert_equal 443, uri.port
    assert_equal "https://h/", uri.to_s

    uri.port = 80
    assert_equal "https://h:80/", uri.to_s

    uri.scheme = "http"
    assert_equal 80, uri.port
    assert_equal "http://h/", uri.to_s
  end

  def test_set_opaque
    uri = @parser.parse("mailto:user@example.com")
    assert_equal "user@example.com", uri.opaque

    uri.opaque = "newuser@example.com"
    assert_equal "newuser@example.com", uri.opaque

    uri = @parser.parse("http://example.com/path")
    assert_raise(URI::InvalidURIError) do
      uri.opaque = "newpath"
    end
  end
end
