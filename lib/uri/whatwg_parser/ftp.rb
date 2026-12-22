# frozen_string_literal: true

require "uri/ftp"

module URI
  class WhatwgParser
    module FTP
      # URI::FTP#initialize treats "//b" and "/%2Fb" as the same path and always
      # stores "/%2Fb". They are different paths in the URL Standard, so restore
      # the parsed one. URI::FTP keeps ";type=" in `typecode`, not in the path.
      def set_raw_path(v) # :nodoc:
        super
        @path, separator, typecode = "/#{v.join("/")}".partition(URI::FTP::TYPECODE_PREFIX)
        set_typecode(typecode) unless separator.empty?
      end
    end
  end
end

URI::FTP.prepend(URI::WhatwgParser::FTP)
