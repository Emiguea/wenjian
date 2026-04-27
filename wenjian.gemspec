require_relative "lib/wenjian/version"

Gem::Specification.new do |spec|
  spec.name          = "wenjian"
  spec.version       = Wenjian::VERSION
  spec.authors       = ["Emiguea"]
  spec.email         = ["your@email.com"]

  spec.summary       = "配置文件转换器 - 支持 YAML/JSON/TOML/INI 格式互转"
  spec.description   = "一个功能强大的配置文件转换器，支持四种格式的双向互转、批量转换、Schema校验和差异预览"
  spec.homepage      = "https://github.com/yourusername/wenjian"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 2.7.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/CHANGELOG.md"

  spec.files         = Dir["{bin,exe,lib}/**/*", "LICENSE", "README.md"]
  spec.bindir        = "exe"
  spec.executables   = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_dependency "thor", "~> 1.3"
  spec.add_dependency "oj", "~> 3.16"
  spec.add_dependency "toml-rb", "~> 2.2"
  spec.add_dependency "inifile", "~> 3.0"
  spec.add_dependency "diffy", "~> 3.4"

  spec.add_development_dependency "rspec", "~> 3.12"
  spec.add_development_dependency "rubocop", "~> 1.50"
end
