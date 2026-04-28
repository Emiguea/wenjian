$LOAD_PATH.unshift File.expand_path("../../lib", __FILE__)
require "wenjian"
require "fileutils"
require "tmpdir"

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups

  config.around(:each, :tmpdir) do |example|
    Dir.mktmpdir do |dir|
      @tmpdir = dir
      example.run
    end
  end
end
