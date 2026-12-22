# frozen_string_literal: true

require_relative "whatwg_parser/core"

URI.send(:remove_const, :DEFAULT_PARSER) if defined?(URI::DEFAULT_PARSER)
URI::DEFAULT_PARSER = URI::WHATWG_PARSER
URI.parser = URI::DEFAULT_PARSER
