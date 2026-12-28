require "uri/generic"

module URI
  class WhatwgParser
    module Generic
      IPV6_ADDRESS_WITHOUT_BRACKETS = /\A[\h.]*:[\h:.]*\z/
      private_constant :IPV6_ADDRESS_WITHOUT_BRACKETS

      def initialize(scheme, userinfo, host, port, registry, path, opaque, query, fragment, parser = DEFAULT_PARSER, arg_check = false)
        @parsed_by_whatwg_parser = parser.is_a?(URI::WhatwgParser)
        unless parser.is_a?(URI::WhatwgParser)
          return super(scheme, userinfo, host, port, registry, path, opaque, query, fragment, parser || URI::RFC3986_PARSER, arg_check)
        end

        @scheme = nil
        @user = nil
        @password = nil
        @host = nil
        @port = nil
        @path = nil
        @raw_path = nil
        @query = nil
        @opaque = nil
        @fragment = nil
        @parser = parser == DEFAULT_PARSER ? nil : parser

        self.set_scheme(scheme)
        self.set_host(host)
        self.set_port(port)
        self.set_userinfo(userinfo)
        self.set_path(path)
        @query = query
        self.set_opaque(opaque)
        @fragment = fragment

        self.set_path("") if !@path && !@opaque
        parser.parse(to_s) if arg_check

        @scheme&.freeze
        self.set_port(self.default_port) if self.default_port && !@port
      end

      def default_port
        return super unless @parsed_by_whatwg_parser

        URI::WhatwgParser::SPECIAL_SCHEME.fetch(@scheme) { super }
      end

      def merge(oth)
        return super unless @parsed_by_whatwg_parser

        parser.join(self.to_s, oth.to_s)
      end
      alias + merge

      def scheme=(v)
        return super unless @parsed_by_whatwg_parser
        return if v.nil? || v.empty?

        parse_result = parser.split("#{v}:", url: self, state_override: :scheme_start_state)
        port = parse_result[3] unless parse_result[3] == default_port
        set_scheme(parse_result[0])
        set_port(port || default_port)
      end

      def user=(v)
        return super unless @parsed_by_whatwg_parser
        return v unless v

        if host.nil? || host.empty? || scheme == "file"
          raise InvalidURIError, "cannot set user when host is nil or file scheme"
        end
        set_user(parser.utf8_percent_encode_string(v, URI::WhatwgParser::USERINFO_PERCENT_ENCODE_SET))
      end

      def password=(v)
        return super unless @parsed_by_whatwg_parser
        return v unless v

        if host.nil? || host.empty? || scheme == "file"
          raise InvalidURIError, "cannot set password when host is nil or file scheme"
        end
        if v.empty?
          set_password(nil)
          set_user(nil) if user&.empty?
        else
          password = parser.utf8_percent_encode_string(v, URI::WhatwgParser::USERINFO_PERCENT_ENCODE_SET)
          set_userinfo("#{user}:#{password}")
        end
      end

      def host=(v)
        return super unless @parsed_by_whatwg_parser
        return if v.nil?

        if @opaque
          raise InvalidURIError, "cannot set host with opaque"
        end

        parse_result = parser.split(v.to_s, url: self, state_override: :host_state)
        set_host(parse_result[2])
        set_port(parse_result[3])
      end

      def hostname=(v)
        return super unless @parsed_by_whatwg_parser
        return if v.nil?

        raise InvalidURIError, "cannot set host with opaque" if @opaque

        v = v.to_s
        v = "[#{v}]" if IPV6_ADDRESS_WITHOUT_BRACKETS.match?(v)

        parse_result = parser.split(v, url: self, state_override: :hostname_state)
        set_host(parse_result[2])
      end

      def port=(v)
        return super unless @parsed_by_whatwg_parser
        return if v.nil?

        if v.to_s.empty?
          set_port(nil)
          return
        end

        if host.nil? || host.empty? || scheme == "file"
          raise InvalidURIError, "cannot set port when host is nil or scheme is file"
        end

        parse_result = parser.split("#{v}:", url: self, state_override: :port_state)
        set_port(parse_result[3])
      end

      def path=(v)
        return super unless @parsed_by_whatwg_parser
        return if v.nil?

        if @opaque
          raise InvalidURIError, "path conflicts with opaque"
        end

        parse_result = parser.split(v.to_s, url: self, state_override: :path_start_state)
        raw_path = parser.path
        set_path(parse_result[5] || "")
        # This must be last, because URI::FTP#set_path changes a leading "/" to "%2F".
        set_raw_path(raw_path)
      end

      def query=(v)
        return super unless @parsed_by_whatwg_parser

        if v.nil? || v.empty?
          @query = nil
          return
        end

        v = v.start_with?("?") ? v[1..-1] : v
        @query = +""

        parse_result = parser.split(v, url: self, state_override: :query_state)
        @query = parse_result[7].to_s
      end

      def fragment=(v)
        return super unless @parsed_by_whatwg_parser

        if v.nil? || v.empty?
          @fragment = nil
          return
        end

        v = v.start_with?("#") ? v[1..-1] : v
        @fragment = +""

        parse_result = parser.split(v, url: self, state_override: :fragment_state)
        @fragment = parse_result[8].to_s
      end

      def userinfo=(userinfo)
        return super unless @parsed_by_whatwg_parser

        return if userinfo.nil?

        user, password = split_userinfo(userinfo)
        # NOTE: `set_user` keeps the old password in `uri` gem before 1.0.4.
        set_password(nil)
        self.user = user.to_s
        self.password = password
      end

      def check_opaque(v)
        return super unless @parsed_by_whatwg_parser

        return v unless v

        if @host || @port || @user
          raise InvalidURIError, "cannot set opaque with host, port, or userinfo"
        end

        self.set_opaque(v)
        # NOTE: WHATWG URL Living Standard doesn't define "opaque" setter. So parse a URL whole.
        parser.parse(to_s)
        true
      end

      def to_s
        return super unless @parsed_by_whatwg_parser

        str = "".dup
        if @scheme
          str << @scheme
          str << ":"
        end

        if !@opaque && (@host || %w[file postgres].include?(@scheme))
          str << "//"
        end
        if self.userinfo
          str << self.userinfo
          str << "@"
        end
        if @host
          str << @host
        end
        if @port && @port != self.default_port
          str << ":"
          str << @port.to_s
        end
        if @host.nil? && @opaque.nil? && @raw_path && @raw_path.length > 1 && @raw_path[0] == ""
          str << "/."
        end
        str << @path if @path
        str << @opaque if @opaque
        if @query
          str << "?"
          str << @query
        end

        if @fragment
          str << "#"
          str << @fragment
        end
        str
      end

      def set_raw_path(v) # :nodoc:
        @raw_path = v
      end
    end
  end
end

URI::Generic.prepend(URI::WhatwgParser::Generic)
