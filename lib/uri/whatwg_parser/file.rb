# frozen_string_literal: true

require "uri/file"

module URI
  class WhatwgParser
    module File
      def set_host(v)
        return super unless scheme_changed_from_file?

        @host = v
      end

      def set_port(v)
        return super unless scheme_changed_from_file?

        @port = v
      end

      def set_userinfo(v)
        return super unless scheme_changed_from_file?

        @user, @password = split_userinfo(v)
      end

      def set_user(v)
        return super unless scheme_changed_from_file?

        set_userinfo(v)
      end

      def set_password(v)
        return super unless scheme_changed_from_file?

        @password = v
      end

      def component
        return super unless scheme_changed_from_file?

        URI::Generic::COMPONENT
      end

      private

      def scheme_changed_from_file?
        @parsed_by_whatwg_parser && !@scheme.nil? && @scheme != "file"
      end
    end
  end
end

URI::File.prepend(URI::WhatwgParser::File)
