require "oj"
require "psych"
require "toml-rb"
require "inifile"
require "json"

module Wenjian
  class Converter
    SUPPORTED_FORMATS = [:yaml, :yml, :json, :toml, :ini].freeze
    FORMAT_EXTENSIONS = {
      ".yaml" => :yaml,
      ".yml" => :yaml,
      ".json" => :json,
      ".toml" => :toml,
      ".ini" => :ini
    }.freeze

    def initialize(config = {})
      @config = {
        indent: 2,
        sort_keys: false,
        pretty_print: true,
        symbolize_keys: false
      }.merge(config)
    end

    def detect_format(file_path)
      ext = File.extname(file_path).downcase
      FORMAT_EXTENSIONS[ext] || infer_format_from_content(file_path)
    end

    def infer_format_from_content(file_path)
      content = File.read(file_path)
      
      if content =~ /^\s*\{/ || content =~ /^\s*\[/
        :json
      elsif content =~ /^\s*\[.*\]\s*$/ || content =~ /^\s*\w+\s*=\s*[^#\[]/
        :ini
      elsif content =~ /^\s*\w+\s*:\s*$/ || content =~ /^\s*-\s+/
        :yaml
      elsif content =~ /^\s*\[\w+\]\s*$/ || content =~ /^\s*\w+\s*=\s*"/
        :toml
      else
        :yaml
      end
    rescue
      :yaml
    end

    def parse(content, format)
      format = format.to_sym
      
      case format
      when :yaml, :yml
        parse_yaml(content)
      when :json
        parse_json(content)
      when :toml
        parse_toml(content)
      when :ini
        parse_ini(content)
      else
        raise ArgumentError, "不支持的格式: #{format}"
      end
    end

    def parse_file(file_path, format = nil)
      format ||= detect_format(file_path)
      content = File.read(file_path)
      parse(content, format)
    end

    def generate(data, format, options = {})
      format = format.to_sym
      opts = @config.merge(options)
      
      case format
      when :yaml, :yml
        generate_yaml(data, opts)
      when :json
        generate_json(data, opts)
      when :toml
        generate_toml(data, opts)
      when :ini
        generate_ini(data, opts)
      else
        raise ArgumentError, "不支持的格式: #{format}"
      end
    end

    def generate_file(data, file_path, format = nil, options = {})
      format ||= detect_format(file_path)
      content = generate(data, format, options)
      File.write(file_path, content)
      content
    end

    def convert(content, from_format, to_format, options = {})
      data = parse(content, from_format)
      generate(data, to_format, options)
    end

    def convert_file(input_path, output_path, options = {})
      from_format = options[:from_format] || detect_format(input_path)
      to_format = options[:to_format] || detect_format(output_path)
      
      data = parse_file(input_path, from_format)
      generate_file(data, output_path, to_format, options)
    end

    private

    def parse_yaml(content)
      Psych.safe_load(content, permitted_classes: [Date, Time])
    rescue Psych::SyntaxError => e
      raise "YAML 解析错误: #{e.message}"
    end

    def parse_json(content)
      Oj.load(content, symbol_keys: @config[:symbolize_keys])
    rescue Oj::ParseError => e
      raise "JSON 解析错误: #{e.message}"
    end

    def parse_toml(content)
      TomlRB.parse(content)
    rescue TomlRB::ParseError => e
      raise "TOML 解析错误: #{e.message}"
    end

    def parse_ini(content)
      ini = IniFile.new(content: content)
      result = {}
      ini.each_section do |section|
        result[section] = ini[section].to_h
      end
      result
    rescue => e
      raise "INI 解析错误: #{e.message}"
    end

    def generate_yaml(data, options)
      Psych.dump(data, indentation: options[:indent])
    end

    def generate_json(data, options)
      if options[:pretty_print]
        Oj.dump(data, indent: options[:indent], mode: :compat)
      else
        Oj.dump(data, mode: :compat)
      end
    end

    def generate_toml(data, options)
      TomlRB.dump(data)
    end

    def generate_ini(data, options)
      ini = IniFile.new
      data.each do |section, values|
        ini[section] = values if values.is_a?(Hash)
      end
      ini.to_s
    end
  end
end
