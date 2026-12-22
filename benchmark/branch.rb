require "benchmark/ips"
require "uri/whatwg_parser"

$VERBOSE = nil

condition = `git name-rev --name-only HEAD`.strip
if RubyVM::YJIT.enabled?
  condition += " with YJIT"
end

Benchmark.ips do |x|
  x.report("parse #{condition}") do
    URI::WHATWG_PARSER.parse("http://www.ruby-lang.org/")
  end

  x.report("parse(multibyte) #{condition}") do
    URI::WHATWG_PARSER.parse("http://日本語.jp")
  end

  x.report("parse(long uri) #{condition}") do
    URI::WHATWG_PARSER.parse("https://user:password@example.com/path/to/resource?query=string#fragment")
  end

  x.save!('/tmp/whatg_parse-benchmark')
  x.compare!
end
