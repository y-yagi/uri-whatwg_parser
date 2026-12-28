# frozen_string_literal: true

require "set"
require "uri"
require_relative "whatwg_parser/error"
require_relative "whatwg_parser/version"
require_relative "whatwg_parser/parser_helper"
require_relative "whatwg_parser/host_parser"
require_relative "whatwg_parser/generic"
require_relative "whatwg_parser/file"
require_relative "whatwg_parser/ftp"
require_relative "whatwg_parser/mailto"

module URI
  class WhatwgParser
    include ParserHelper

    SPECIAL_SCHEME = { "ftp" => 21, "file" => nil, "http" => 80, "https" => 443, "ws" => 80, "wss" => 443 }.freeze

    FRAGMENT_PERCENT_ENCODE_SET = (C0_CONTROL_PERCENT_ENCODE_SET | Set[" ", "\"", "<", ">", "`"]).freeze
    QUERY_PERCENT_ENCODE_SET = (C0_CONTROL_PERCENT_ENCODE_SET | Set[" ", "\"", "#", "<", ">"]).freeze
    SPECIAL_QUERY_PERCENT_ENCODE_SET = (QUERY_PERCENT_ENCODE_SET | Set["'"]).freeze
    PATH_PERCENT_ENCODE_SET = (QUERY_PERCENT_ENCODE_SET | Set["?", "^", "`", "{", "}"]).freeze
    USERINFO_PERCENT_ENCODE_SET = (PATH_PERCENT_ENCODE_SET | Set["/", ":", ";", "=", "@", "[", "\\", "]", "|"]).freeze

    SINGLE_DOT_PATH_SEGMENTS = Set[".", "%2e", "%2E"].freeze
    DOUBLE_DOT_PATH_SEGMENTS = Set["..", ".%2e", ".%2E", "%2e.", "%2e%2e", "%2e%2E", "%2E.", "%2E%2e", "%2E%2E"].freeze

    WINDOWS_DRIVE_LETTER = Regexp.new("\\A([a-zA-Z][:|])\\z").freeze
    NORMALIZED_WINDOWS_DRIVE_LETTER = Regexp.new("\\A([a-zA-Z][:])\\z").freeze
    FILE_OTHERWISE_CODE_POINTS = Set["/", "\\", "?", "#"].freeze

    VALID_SIGNS_FOR_SCHEME = Set["+", "-", "."].freeze
    DELIMITER_SIGNS = Set["/", "?", "#"].freeze

    WS_SCHEMES = Set["ws", "wss"].freeze

    ASCII_ALPHA_LOWERCASE = Set.new(("a".."z").to_a).freeze
    ASCII_ALPHA_UPPERCASE = Set.new(("A".."Z").to_a).freeze
    ASCII_DIGIT = Set.new(("0".."9").to_a).freeze

    SCHEME_PREFIX = /\A[a-zA-Z][a-zA-Z0-9+\-.]*:/
    LEADING_C0_CONTROL_OR_SPACE = /\A[\x00-\x20]+/

    class Worker # :nodoc:
      include ParserHelper

      attr_reader :path

      def initialize
        reset
        @host_parser = HostParser.new
      end

      def split(input, base: nil, url: nil, state_override: nil) # :nodoc:
        reset
        @base = nil
        if base != nil
          ary = split(base, base: nil)
          @base = { scheme: ary[0], userinfo: ary[1], host: ary[2], port: ary[3], query: ary[7], fragment: ary[8]}
          @base_path = @path
          reset
        end

        if url
          raise ArgumentError, "bad argument (expected URI object)" unless url.is_a?(URI::Generic)
          @parse_result.merge!(url.component.zip(url.send(:component_ary)).to_h)
          @username = url.user
          @password = url.password
          @parse_result.delete(:userinfo)
          @special_url = special_url?(@parse_result[:scheme])
        end

        if state_override
          @state = state_override.to_sym
          @state_override = @state
          raise ArgumentError, "state override is invalid" if !state_override.to_s.end_with?("_state") || !respond_to?(@state_override, private: true)
        else
          raise ParseError, "uri can't be empty" if (input.nil? || input.empty?) && @base.nil?
          input = "" if input.nil?
        end

        input = input.dup

        raise ParseError, "input contains an invalid byte sequence" unless input.valid_encoding?

        unless url
          remove_c0_control_or_space!(input)
        end

        input.delete!("\t\n\r") if /[\t\n\r]/.match?(input)

        @input_chars = input.chars
        input_chars_length = @input_chars.length
        @pos = 0

        while @pos <= input_chars_length
          dispatch_state(@input_chars[@pos])
          break if @terminate
          @pos += 1
        end

        if @password
          userinfo = "#{@username}:#{@password}"
        else
          userinfo = @username
        end
        if @path
          if @path.is_a?(Array)
            path = "/#{@path.join("/")}"
          else
            opaque = @path
          end
        end
        [@parse_result[:scheme], userinfo, @parse_result[:host], @parse_result[:port], nil, path, opaque, @parse_result[:query], @parse_result[:fragment]]
      end

      private

      def dispatch_state(c)
        case @state
        when :scheme_start_state                     then scheme_start_state(c)
        when :scheme_state                           then scheme_state(c)
        when :no_scheme_state                        then no_scheme_state(c)
        when :special_relative_or_authority_state    then special_relative_or_authority_state(c)
        when :path_or_authority_state                then path_or_authority_state(c)
        when :relative_state                         then relative_state(c)
        when :relative_slash_state                   then relative_slash_state(c)
        when :special_authority_slashes_state        then special_authority_slashes_state(c)
        when :special_authority_ignore_slashes_state then special_authority_ignore_slashes_state(c)
        when :authority_state                        then authority_state(c)
        when :host_state                             then host_state(c)
        when :hostname_state                         then hostname_state(c)
        when :port_state                             then port_state(c)
        when :file_state                             then file_state(c)
        when :file_slash_state                       then file_slash_state(c)
        when :file_host_state                        then file_host_state(c)
        when :path_start_state                       then path_start_state(c)
        when :path_state                             then path_state(c)
        when :opaque_path_state                      then opaque_path_state(c)
        when :query_state                            then query_state(c)
        when :fragment_state                         then fragment_state(c)
        end
      end

      def reset
        @buffer = +""
        @at_sign_seen = nil
        @password_token_seen = nil
        @inside_brackets = nil
        @path = nil
        @username = nil
        @password = nil
        @parse_result = {}
        @state_override = nil
        @state = :scheme_start_state
        @special_url = nil
        @terminate = nil
      end

      def scheme_start_state(c)
        if ASCII_ALPHA_LOWERCASE.include?(c)
          @buffer << c
          @state = :scheme_state
        elsif ASCII_ALPHA_UPPERCASE.include?(c)
          @buffer << c.downcase
          @state = :scheme_state
        elsif @state_override.nil?
          @pos -= 1
          @state = :no_scheme_state
        else
          raise ParseError, "scheme is invalid value"
        end
      end

      def scheme_state(c)
        if ASCII_ALPHA_LOWERCASE.include?(c) || ASCII_DIGIT.include?(c) || VALID_SIGNS_FOR_SCHEME.include?(c)
          @buffer << c
        elsif ASCII_ALPHA_UPPERCASE.include?(c)
          @buffer << c.downcase
        elsif c == ":"
          if @state_override
            if (special_url? && !special_url?(@buffer)) ||
              (!special_url? && special_url?(@buffer)) ||
              ((includes_credentials? || (!@parse_result[:port].nil? && @parse_result[:port] != SPECIAL_SCHEME[@parse_result[:scheme]])) && @buffer == "file") ||
              (@parse_result[:scheme] == "file" && @parse_result[:host]&.empty?)
              @terminate = true
              return
            end
          end

          @parse_result[:scheme] = @buffer
          @special_url = special_url?(@buffer)

          if @state_override
            if SPECIAL_SCHEME[@buffer] == @parse_result[:port]
              @parse_result[:port] = nil
            end
            @terminate = true
            return
          end

          @buffer = +""

          if @parse_result[:scheme] == "file"
            @state = :file_state
          elsif special_url? && !@base.nil? && @parse_result[:scheme] == @base[:scheme]
            @state = :special_relative_or_authority_state
          elsif special_url?
            @state = :special_authority_slashes_state
          elsif @input_chars[@pos + 1] == "/"
            @state = :path_or_authority_state
            @pos += 1
          else
            @path = +""
            @state = :opaque_path_state
          end
        elsif @state_override.nil?
          @buffer.clear
          @pos = -1
          @state = :no_scheme_state
        else
          raise ParseError, "parsing scheme failed"
        end
      end

      def no_scheme_state(c)
        raise ParseError, "scheme is missing" if @base.nil? || (has_opaque_path?(@base_path) && c != "#")

        if has_opaque_path?(@base_path) && c == "#"
          @parse_result[:scheme] = @base[:scheme]
          @special_url = special_url?(@base[:scheme])
          @path = @base_path
          @parse_result[:query] = @base[:query]
          @parse_result[:fragment] = +""
          @state = :fragment_state
        elsif @base[:scheme] != "file"
          @state = :relative_state
          @pos -= 1
        else
          @state = :file_state
          @pos -= 1
        end
      end

      def special_relative_or_authority_state(c)
        if c == "/" && @input_chars[@pos + 1] == "/"
          @state = :special_authority_ignore_slashes_state
          @pos -= 1
        else
          @state = :relative_state
          @pos -= 1
        end
      end

      def path_or_authority_state(c)
        if c == "/"
          @state = :authority_state
        else
          @state = :path_state
          @pos -= 1
        end
      end

      def relative_state(c)
        @parse_result[:scheme] = @base[:scheme]
        @special_url = special_url?(@base[:scheme])
        if c == "/"
          @state = :relative_slash_state
        elsif special_url? && c == "\\"
          @state = :relative_slash_state
        else
          @username, @password = @base[:userinfo].split(":") if @base[:userinfo]
          @parse_result[:host] = @base[:host]
          @parse_result[:port] = @base[:port]
          @path = @base_path
          @parse_result[:query] = @base[:query]

          if c == "?"
            @parse_result[:query] = +""
            @state = :query_state
          elsif c == "#"
            @parse_result[:fragment] = +""
            @state = :fragment_state
          elsif !c.nil?
            @parse_result[:query] = nil
            shorten_url_path
            @state = :path_state
            @pos -= 1
          end
        end
      end

      def relative_slash_state(c)
        if @special_url && (c == "/" || c == "\\")
          @state = :special_authority_ignore_slashes_state
        elsif c == "/"
          @state = :authority_state
        else
          @username, @password = @base[:userinfo].split(":") if @base[:userinfo]
          @parse_result[:host] = @base[:host]
          @parse_result[:port] = @base[:port]
          @state = :path_state
          @pos -= 1
        end
      end

      def special_authority_slashes_state(c)
        if c == "/" && @input_chars[@pos + 1] == "/"
          @state = :special_authority_ignore_slashes_state
          @pos += 1
        else
          @state = :special_authority_ignore_slashes_state
          @pos -= 1
        end
      end

      def special_authority_ignore_slashes_state(c)
        if c != "/" && c != "\\"
          @state = :authority_state
          @pos -= 1
        end
      end

      def authority_state(c)
        if c == "@"
          @buffer.prepend("%40") if @at_sign_seen
          @at_sign_seen = true
          @buffer.each_char do |char|
            if char == ":" && !@password_token_seen
              @password_token_seen = true
              next
            end

            encoded_char = utf8_percent_encode(char, USERINFO_PERCENT_ENCODE_SET)

            if @password_token_seen
              (@password ||= +"") << encoded_char
            else
              (@username ||= +"") << encoded_char
            end
          end

          @buffer.clear
        elsif c.nil? || DELIMITER_SIGNS.include?(c) || (@special_url && c == "\\")
          raise ParseError, "host is missing" if @at_sign_seen && @buffer.empty?

          @pos -= (@buffer.size + 1)
          @buffer.clear
          @state = :host_state
        else
          @buffer << c
        end
      end

      def host_state(c)
        if @state_override && @parse_result[:scheme] == "file"
          @pos -= 1
          @state = :file_host_state
        elsif c == ":" && !@inside_brackets
          raise ParseError, "host is missing" if @buffer.empty?
          raise ParseError, "invalid host" if @state_override && @state_override == :hostname_state

          @parse_result[:host] = @host_parser.parse(@buffer, !@special_url)
          @buffer.clear
          @state = :port_state
        elsif c.nil? || DELIMITER_SIGNS.include?(c) || (@special_url && c == "\\")
          @pos -= 1
          if @special_url && @buffer.empty?
            raise ParseError, "host is missing"
          elsif @state_override && @buffer.empty? && (includes_credentials? || !@parse_result[:port].nil?)
            raise ParseError, "invalid host"
          else
            @parse_result[:host] = @host_parser.parse(@buffer, !@special_url)
            @buffer.clear
            @state = :path_start_state
            if @state_override
              @terminate = true
              return
            end
          end
        else
          @inside_brackets = true if c == "["
          @inside_brackets = false if c == "]"
          @buffer << c
        end
      end

      alias hostname_state host_state

      def port_state(c)
        if ASCII_DIGIT.include?(c)
          @buffer << c
        elsif c.nil? || DELIMITER_SIGNS.include?(c) || (@special_url && c == "\\") || @state_override
          unless @buffer.empty?
            port = @buffer.to_i
            raise ParseError, "port is invalid value" if port < 0 || port > 65535
            if SPECIAL_SCHEME[@parse_result[:scheme]] == port
              @parse_result[:port] = nil
            else
              @parse_result[:port] = port
            end

            @buffer.clear
            if @state_override
              @terminate = true
              return
            end
          end

          @state = :path_start_state
          @pos -= 1
        else
          raise ParseError, "port is invalid value"
        end
      end

      def file_state(c)
        @parse_result[:scheme] = "file"
        @special_url = true
        @parse_result[:host] = nil
        if c == "/" || c == "\\"
          @state = :file_slash_state
        elsif !@base.nil? && @base[:scheme] == "file"
          @parse_result[:host] = @base[:host]
          @path = @base_path
          @parse_result[:query] = @base[:query]
          if c == "?"
            @parse_result[:query] = +""
            @state = :query_state
          elsif c == "#"
            @parse_result[:fragment] = +""
            @state = :fragment_state
          elsif !c.nil?
            @parse_result[:query] = nil
            if !starts_with_windows_drive_letter?(rest)
              shorten_url_path
            else
              @path = nil
            end
            @state = :path_state
            @pos -= 1
          end
        else
          @state = :path_state
          @pos -= 1
        end
      end

      def file_slash_state(c)
        if c == "/" || c == "\\"
          @state = :file_host_state
        else
          if !@base.nil? && @base[:scheme] == "file"
            @parse_result[:host] = @base[:host]
            if !starts_with_windows_drive_letter?(rest) && @base_path && normalized_windows_drive_letter?(@base_path[0])
              @path = [] if @path.nil?
              @path << @base_path[0]
            end
          end
          @state = :path_state
          @pos -= 1
        end
      end

      def file_host_state(c)
        if c.nil? || DELIMITER_SIGNS.include?(c) || (@special_url && c == "\\")
          @pos -= 1

          if !@state_override && windows_drive_letter?(@buffer)
            @state = :path_state
          elsif @buffer.empty?
            @parse_result[:host] = nil
            if @state_override
              @terminate = true
              return
            end
            @state = :path_start_state
          else
            host = @host_parser.parse(@buffer, !@special_url)
            host = "" if host == "localhost"
            @parse_result[:host] = host
            if @state_override
              @terminate = true
              return
            end
            @buffer.clear
            @state = :path_start_state
          end
        else
          @buffer << c unless c.nil?
        end
      end

      def path_start_state(c)
        if @special_url
          @pos -= 1 if c != "/" && c != "\\"
          @state = :path_state
        elsif !@state_override && c == "?"
          @parse_result[:query] = +""
          @state = :query_state
        elsif !@state_override && c == "#"
          @parse_result[:fragment] = +""
          @state = :fragment_state
        elsif c != nil
          @pos -= 1 if c != "/"
          @state = :path_state
        elsif @state_override && @parse_result[:host].nil?
          @path ||= []
          @path << ""
        end
      end

      def path_state(c)
        @path ||= []

        if (c.nil? || c == "/") || (@special_url && c == "\\") || (!@state_override && (c == "?" || c == "#"))
          if double_dot_path_segments?(@buffer)
            shorten_url_path

            if c != "/" && !(@special_url && c == "\\")
              @path << ""
            end
          elsif single_dot_path_segments?(@buffer) && c != "/" && !((@special_url && c == "\\"))
            @path << ""
          elsif !single_dot_path_segments?(@buffer)
            if @parse_result[:scheme] == "file" && @path.empty? && windows_drive_letter?(@buffer)
              @buffer[1] = ":"
            end

            @path << @buffer
          end

          @buffer = +""

          if c == "?"
            @parse_result[:query] = +""
            @state = :query_state
          elsif c == "#"
            @parse_result[:fragment] = +""
            @state = :fragment_state
          end
        else
          @buffer << utf8_percent_encode(c, PATH_PERCENT_ENCODE_SET)
        end
      end

      def opaque_path_state(c)
        if c == "?"
          @parse_result[:query] = +""
          @state = :query_state
        elsif c == "#"
          @parse_result[:fragment] = +""
          @state = :fragment_state
        elsif c == " "
          first_of_rest = @input_chars[@pos + 1]
          if first_of_rest == "?" || first_of_rest == "#"
            @path << "%20"
          else
            @path << " "
          end
        elsif !c.nil?
          @path << utf8_percent_encode(c, C0_CONTROL_PERCENT_ENCODE_SET)
        end
      end

      def query_state(c)
        if c.nil? || (!@state_override && c == "#")
          query_percent_encode_set = @special_url ? SPECIAL_QUERY_PERCENT_ENCODE_SET : QUERY_PERCENT_ENCODE_SET
          # TODO: We need to consider encoding here.
          @parse_result[:query] = utf8_percent_encode_string(@buffer, query_percent_encode_set)
          @buffer.clear
          if c == "#"
            @parse_result[:fragment] = +""
            @state = :fragment_state
          end
        elsif !c.nil?
          @buffer << c
        end
      end

      def fragment_state(c)
        return if c.nil?
        (@parse_result[:fragment] ||= +"") << utf8_percent_encode(c, FRAGMENT_PERCENT_ENCODE_SET)
      end

      def windows_drive_letter?(str)
        WINDOWS_DRIVE_LETTER.match?(str)
      end

      def starts_with_windows_drive_letter?(str)
        return false if str.length < 2
        return false unless windows_drive_letter?(str[0, 2])
        str.length == 2 || FILE_OTHERWISE_CODE_POINTS.include?(str[2])
      end

      def normalized_windows_drive_letter?(str)
        NORMALIZED_WINDOWS_DRIVE_LETTER.match?(str)
      end

      def special_url?(str = @parse_result[:scheme])
        SPECIAL_SCHEME.key?(str)
      end

      def single_dot_path_segments?(c)
        SINGLE_DOT_PATH_SEGMENTS.include?(c)
      end

      def double_dot_path_segments?(c)
        DOUBLE_DOT_PATH_SEGMENTS.include?(c)
      end

      def shorten_url_path
        return if @path.nil? || @path.is_a?(String)
        return if @parse_result[:scheme] == "file" && @path.length == 1 && normalized_windows_drive_letter?(@path.first)
        @path.pop
      end

      def includes_credentials?
        (@username && !@username.empty?) || (@password && !@password.empty?)
      end

      def rest
        @input_chars[@pos..]&.join
      end

      if RUBY_VERSION >= "4.0"
        def remove_c0_control_or_space!(str)
          if /[\u0000-\u0020]/.match?(str)
            str.strip!("\u0000-\u0020")
          end
        end
      else
        def remove_c0_control_or_space!(str)
          if /[\u0000-\u0020]/.match?(str)
            str.sub!(/\A[\u0000-\u0020]*/, "")
            str.sub!(/[\u0000-\u0020]*\z/, "")
          end
        end
      end

      def has_opaque_path?(path)
        path.is_a?(String)
      end
    end

    def initialize # :nodoc:
      freeze
    end

    def regexp # :nodoc:
      {}
    end

    def parse(input, base: nil, url: nil, state_override: nil) # :nodoc:
      return RFC3986_PARSER.parse(input) if relative_without_base?(input, base, url, state_override)

      parts = self.split(input, base: base, url: url, state_override: state_override)
      raw_path = worker.path
      uri = URI.for(*parts, self)
      uri.set_raw_path(raw_path)
      uri
    end

    def split(input, base: nil, url: nil, state_override: nil) # :nodoc:
      return RFC3986_PARSER.split(input) if relative_without_base?(input, base, url, state_override)

      worker.split(input, base: base, url: url, state_override: state_override)
    end

    def join(*uris) # :nodoc:
      return parse(uris[0].to_s) if uris.size == 1

      base, input = uris.shift(2)
      uri = parse(input.to_s, base: base.to_s)
      uris.each do |input|
        uri = parse(input.to_s, base: uri.to_s)
      end

      uri
    end

    def path # :nodoc:
      worker.path
    end

    # The URL Standard doesn't define these. They are kept for callers of
    # URI::DEFAULT_PARSER that use the `uri` gem API. Like URI::RFC3986_PARSER,
    # they delegate to URI::RFC2396_PARSER and warn when $VERBOSE is true.
    def escape(...) # :nodoc:
      warn "URI::WhatwgParser#escape is obsolete. Use URI::RFC2396_PARSER.escape explicitly.", uplevel: 1 if $VERBOSE
      RFC2396_PARSER.escape(...)
    end

    def unescape(...) # :nodoc:
      warn "URI::WhatwgParser#unescape is obsolete. Use URI::RFC2396_PARSER.unescape explicitly.", uplevel: 1 if $VERBOSE
      RFC2396_PARSER.unescape(...)
    end

    def make_regexp(...) # :nodoc:
      warn "URI::WhatwgParser#make_regexp is obsolete. Use URI::RFC2396_PARSER.make_regexp explicitly.", uplevel: 1 if $VERBOSE
      RFC2396_PARSER.make_regexp(...)
    end

    def extract(...) # :nodoc:
      warn "URI::WhatwgParser#extract is obsolete. Use URI::RFC2396_PARSER.extract explicitly.", uplevel: 1 if $VERBOSE
      RFC2396_PARSER.extract(...)
    end

    private

    # The URL Standard has no relative URLs without a base, but callers of
    # URI.parse (e.g. "/abc") rely on the `uri` gem accepting them. Input with
    # no scheme and no base is therefore left to RFC3986_PARSER. Everything
    # else, including `url:` and `state_override:` (setters), follows the standard.
    def relative_without_base?(input, base, url, state_override)
      return false if base || url || state_override || !input.is_a?(String)
      return false unless input.valid_encoding?
      return false if input.match?(SCHEME_PREFIX)

      !input.delete("\t\n\r").sub(LEADING_C0_CONTROL_OR_SPACE, "").match?(SCHEME_PREFIX)
    end

    def convert_to_uri(uri)
      if uri.is_a?(URI::Generic)
        uri
      elsif uri = String.try_convert(uri)
        parse(uri)
      else
        raise ArgumentError,
          "bad argument (expected URI object or URI string)"
      end
    end

    def worker
      Thread.current.thread_variable_get(:uri_whatwg_parser_worker) ||
        Thread.current.thread_variable_set(:uri_whatwg_parser_worker, Worker.new)
    end
  end

  WHATWG_PARSER = URI::WhatwgParser.new
  Ractor.make_shareable(WHATWG_PARSER) if defined?(Ractor)
end
