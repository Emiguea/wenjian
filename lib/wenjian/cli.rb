require "thor"
require "diffy"
require "fileutils"
require_relative "converter"
require_relative "config"
require_relative "batch_processor"
require_relative "schema_validator"

module Wenjian
  class CLI < Thor
    class_option :config, type: :string, aliases: "-c", desc: "配置文件路径"
    class_option :indent, type: :numeric, aliases: "-i", default: 2, desc: "输出缩进空格数"
    class_option :pretty, type: :boolean, aliases: "-p", default: true, desc: "美化输出"
    class_option :dry_run, type: :boolean, aliases: "-d", desc: "试运行模式，不实际写入文件"
    class_option :verbose, type: :boolean, aliases: "-v", desc: "详细输出"

    def initialize(*args)
      super
      @config = Wenjian::Config.new(options[:config])
      @converter = Wenjian::Converter.new(
        indent: options[:indent],
        pretty_print: options[:pretty]
      )
    end

    desc "convert [INPUT] [OUTPUT]", "转换配置文件格式"
    option :from, type: :string, aliases: "-f", desc: "源格式 (yaml/json/toml/ini)"
    option :to, type: :string, aliases: "-t", desc: "目标格式 (yaml/json/toml/ini)"
    option :schema, type: :string, aliases: "-s", desc: "Schema 文件路径，用于校验"
    def convert(input = nil, output = nil)
      if input.nil? && $stdin.tty?
        say_error "请提供输入文件或使用标准输入"
        exit 1
      end

      content = if input
                  File.read(input)
                else
                  $stdin.read
                end

      from_format = options[:from] || (input ? @converter.detect_format(input) : infer_format_from_stdin(content))
      to_format = options[:to] || (output ? @converter.detect_format(output) : :yaml)

      validate_schema(content, from_format, options[:schema]) if options[:schema]

      result = @converter.convert(content, from_format, to_format)

      if options[:dry_run] && output
        if File.exist?(output)
          original = File.read(output)
          show_diff(original, result)
        else
          say "文件不存在，将创建新文件"
          say result
        end
      elsif output
        if options[:verbose]
          say "转换完成: #{input} -> #{output}"
        end
        File.write(output, result)
      else
        puts result
      end
    end

    desc "batch [DIRECTORY]", "批量转换目录中的配置文件"
    option :from, type: :string, aliases: "-f", desc: "源格式 (yaml/json/toml/ini)"
    option :to, type: :string, aliases: "-t", desc: "目标格式 (yaml/json/toml/ini)"
    option :recursive, type: :boolean, aliases: "-r", default: true, desc: "递归处理子目录"
    option :pattern, type: :string, aliases: "-P", desc: "文件匹配模式 (如: *.yaml)"
    option :output_dir, type: :string, aliases: "-o", desc: "输出目录"
    def batch(directory = ".")
      processor = Wenjian::BatchProcessor.new(
        directory: directory,
        from_format: options[:from],
        to_format: options[:to],
        recursive: options[:recursive],
        pattern: options[:pattern],
        output_dir: options[:output_dir],
        dry_run: options[:dry_run],
        verbose: options[:verbose]
      )

      results = processor.process

      if options[:verbose]
        say "处理完成:"
        say "  成功: #{results[:success].count}"
        say "  失败: #{results[:failed].count}"
        
        unless results[:failed].empty?
          say "\n失败的文件:"
          results[:failed].each do |file, error|
            say "  #{file}: #{error}"
          end
        end
      end
    end

    desc "validate [FILE]", "校验配置文件格式"
    option :schema, type: :string, aliases: "-s", desc: "Schema 文件路径"
    option :format, type: :string, aliases: "-f", desc: "文件格式 (yaml/json/toml/ini)"
    def validate(file)
      format = options[:format] || @converter.detect_format(file)
      content = File.read(file)

      if options[:schema]
        validator = Wenjian::SchemaValidator.new(options[:schema])
        data = @converter.parse(content, format)
        result = validator.validate(data)
        
        if result[:valid]
          say "✓ 校验通过"
        else
          say_error "✗ 校验失败"
          result[:errors].each do |error|
            say_error "  - #{error}"
          end
          exit 1
        end
      else
        begin
          @converter.parse(content, format)
          say "✓ 格式正确"
        rescue => e
          say_error "✗ 格式错误: #{e.message}"
          exit 1
        end
      end
    end

    desc "config [SUBCOMMAND]", "管理配置"
    subcommand "config", ConfigCommands

    desc "version", "显示版本信息"
    def version
      say "wenjian v#{Wenjian::VERSION}"
    end

    private

    def infer_format_from_stdin(content)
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
    end

    def validate_schema(content, format, schema_path)
      data = @converter.parse(content, format)
      validator = Wenjian::SchemaValidator.new(schema_path)
      result = validator.validate(data)
      
      unless result[:valid]
        say_error "Schema 校验失败:"
        result[:errors].each do |error|
          say_error "  - #{error}"
        end
        exit 1
      end
    end

    def show_diff(original, new_content)
      diff = Diffy::Diff.new(original, new_content, context: 3)
      puts diff.to_s(:color)
    end
  end

  class ConfigCommands < Thor
    class_option :config, type: :string, aliases: "-c", desc: "配置文件路径"

    desc "list", "列出当前配置"
    def list
      config = Wenjian::Config.new(options[:config])
      config_data = config.all
      
      if config_data.empty?
        say "当前没有配置"
      else
        config_data.each do |key, value|
          say "#{key}: #{value}"
        end
      end
    end

    desc "get [KEY]", "获取配置项"
    def get(key)
      config = Wenjian::Config.new(options[:config])
      value = config.get(key)
      
      if value.nil?
        say "配置项不存在: #{key}"
      else
        say value.to_s
      end
    end

    desc "set [KEY] [VALUE]", "设置配置项"
    def set(key, value)
      config = Wenjian::Config.new(options[:config])
      config.set(key, parse_value(value))
      say "已设置: #{key} = #{value}"
    end

    desc "unset [KEY]", "删除配置项"
    def unset(key)
      config = Wenjian::Config.new(options[:config])
      config.unset(key)
      say "已删除: #{key}"
    end

    private

    def parse_value(value)
      case value
      when "true" then true
      when "false" then false
      when /^\d+$/ then value.to_i
      when /^\d+\.\d+$/ then value.to_f
      else value
      end
    end
  end
end
