require "fileutils"
require "diffy"
require_relative "converter"

module Wenjian
  class BatchProcessor
    DEFAULT_EXTENSIONS = {
      yaml: [".yaml", ".yml"],
      json: [".json"],
      toml: [".toml"],
      ini: [".ini"]
    }.freeze

    def initialize(options = {})
      @options = {
        directory: ".",
        from_format: nil,
        to_format: :yaml,
        recursive: true,
        pattern: nil,
        output_dir: nil,
        dry_run: false,
        verbose: false,
        indent: 2,
        pretty_print: true
      }.merge(options)

      @converter = Converter.new(
        indent: @options[:indent],
        pretty_print: @options[:pretty_print]
      )
    end

    def process
      results = {
        success: [],
        failed: [],
        skipped: [],
        total: 0
      }

      files = find_files
      results[:total] = files.size

      files.each do |file|
        process_file(file, results)
      end

      results
    end

    private

    def find_files
      pattern = @options[:pattern] || default_pattern
      
      if @options[:recursive]
        Dir.glob(File.join(@options[:directory], "**", pattern))
      else
        Dir.glob(File.join(@options[:directory], pattern))
      end.select { |f| File.file?(f) }
    end

    def default_pattern
      if @options[:from_format]
        extensions = DEFAULT_EXTENSIONS[@options[:from_format].to_sym] || []
        if extensions.size == 1
          "*#{extensions.first}"
        else
          "*.{#{extensions.map { |e| e[1..-1] }.join(',')}}"
        end
      else
        "*.{yaml,yml,json,toml,ini}"
      end
    end

    def process_file(file, results)
      from_format = @options[:from_format] || @converter.detect_format(file)
      
      # 如果指定了源格式但文件不匹配，跳过
      if @options[:from_format] && !matches_format?(file, @options[:from_format])
        results[:skipped] << file if @options[:verbose]
        return
      end

      output_path = generate_output_path(file)

      begin
        if @options[:dry_run]
          process_dry_run(file, output_path, from_format, results)
        else
          process_actual(file, output_path, from_format, results)
        end
      rescue => e
        results[:failed] << [file, e.message]
        puts "错误: #{file} - #{e.message}" if @options[:verbose]
      end
    end

    def process_actual(file, output_path, from_format, results)
      data = @converter.parse_file(file, from_format)
      
      # 创建输出目录
      FileUtils.mkdir_p(File.dirname(output_path)) unless File.directory?(File.dirname(output_path))
      
      @converter.generate_file(data, output_path, @options[:to_format])
      results[:success] << file
      
      if @options[:verbose]
        puts "转换成功: #{file} -> #{output_path}"
      end
    end

    def process_dry_run(file, output_path, from_format, results)
      data = @converter.parse_file(file, from_format)
      new_content = @converter.generate(data, @options[:to_format])

      if File.exist?(output_path)
        original = File.read(output_path)
        if original == new_content
          results[:skipped] << file
          puts "无变化: #{file}" if @options[:verbose]
        else
          results[:success] << file
          puts "差异预览: #{file} -> #{output_path}" if @options[:verbose]
          show_diff(original, new_content)
        end
      else
        results[:success] << file
        puts "新文件预览: #{output_path}" if @options[:verbose]
        puts new_content if @options[:verbose]
      end
    end

    def generate_output_path(input_path)
      if @options[:output_dir]
        # 计算相对路径
        relative_path = Pathname.new(input_path).relative_path_from(Pathname.new(@options[:directory]))
        # 更改扩展名
        new_ext = default_extension(@options[:to_format])
        new_basename = File.basename(input_path, ".*") + new_ext
        # 构建新路径
        File.join(@options[:output_dir], File.dirname(relative_path), new_basename)
      else
        # 在同一目录下，更改扩展名
        dir = File.dirname(input_path)
        new_ext = default_extension(@options[:to_format])
        new_basename = File.basename(input_path, ".*") + new_ext
        File.join(dir, new_basename)
      end
    end

    def default_extension(format)
      extensions = DEFAULT_EXTENSIONS[format.to_sym]
      extensions ? extensions.first : ".yaml"
    end

    def matches_format?(file, format)
      extensions = DEFAULT_EXTENSIONS[format.to_sym] || []
      extensions.any? { |ext| file.end_with?(ext) }
    end

    def show_diff(original, new_content)
      diff = Diffy::Diff.new(original, new_content, context: 3)
      puts diff.to_s(:color)
    end
  end
end
