# frozen_string_literal: true

require "uri/mailto"

module URI
  class WhatwgParser
    module MailTo
      # URI::MailTo#initialize reads headers from an opaque part such as
      # "a@example.com?subject=hi", but the URL Standard splits the query from
      # the opaque path. Join them while the headers are parsed.
      def initialize(scheme, userinfo, host, port, registry, path, opaque, query, fragment, parser = DEFAULT_PARSER, arg_check = false)
        return super unless parser.is_a?(URI::WhatwgParser) && opaque && query

        super(scheme, userinfo, host, port, registry, path, "#{opaque}?#{query}", query, fragment, parser, arg_check)
        @opaque = opaque
      end

      def query=(v)
        super
        set_headers(@query) if @parsed_by_whatwg_parser
      end

      def headers=(v)
        super
        @query = v.nil? || v.empty? ? nil : v if @parsed_by_whatwg_parser
      end
    end
  end
end

URI::MailTo.prepend(URI::WhatwgParser::MailTo)
