require "psych"
require "fileutils"

module Wenjian
  class Config
    DEFAULT_CONFIG = {
      indent: 2,
      pretty_print: true,
      sort_keys: false,
      symbolize_keys: false,
      default_format: :yaml,
      mappings: {
        # 字段映射规则示例
        # "source_field" => "target_field"
      },
      exclusions: [
        # 要排除的字段列表
      ]
    }.freeze

    attr_reader :config_path

    def initialize(config_path = nil)
      @config_path = config_path || default_config_path
      @config = load_config
    end

    def get(key)
      key = key.to_s
      @config.dig(*key.split("."))
    end

    def set(key, value)
      key = key.to_s
      keys = key.split(".")
      last_key = keys.pop
      
      current = @config
      keys.each do |k|
        current[k] ||= {}
        current = current[k]
      end
      
      current[last_key] = value
      save_config
    end

    def unset(key)
      key = key.to_s
      keys = key.split(".")
      last_key = keys.pop
      
      current = @config
      keys.each do |k|
        return unless current.key?(k)
        current = current[k]
      end
      
      current.delete(last_key)
      save_config
    end

    def all
      @config.dup
    end

    def to_hash
      @config.dup
    end

    def [](key)
      get(key)
    end

    def []=(key, value)
      set(key, value)
    end

    private

    def default_config_path
      home = ENV["HOME"] || ENV["USERPROFILE"]
      File.join(home, ".config", "wenjian", "config.yaml")
    end

    def load_config
      if File.exist?(@config_path)
        begin
          user_config = Psych.safe_load(File.read(@config_path), permitted_classes: [Symbol])
          deep_merge(DEFAULT_CONFIG.dup, user_config)
        rescue Psych::SyntaxError => e
          warn "配置文件格式错误: #{e.message}, 使用默认配置"
          DEFAULT_CONFIG.dup
        end
      else
        DEFAULT_CONFIG.dup
      end
    end

    def save_config
      dir = File.dirname(@config_path)
      FileUtils.mkdir_p(dir) unless File.directory?(dir)
      
      # 只保存与默认配置不同的部分
      config_to_save = diff_config(@config, DEFAULT_CONFIG)
      
      File.write(@config_path, Psych.dump(config_to_save))
    end

    def deep_merge(base, override)
      return base if override.nil?
      
      base.each do |key, value|
        if base[key].is_a?(Hash) && override[key].is_a?(Hash)
          deep_merge(base[key], override[key])
        elsif override.key?(key.to_s) || override.key?(key.to_sym)
          base[key] = override[key.to_s] || override[key.to_sym]
        end
      end
      
      # 处理 base 中没有但 override 中有的键
      override.each do |key, value|
        unless base.key?(key.to_s) || base.key?(key.to_sym)
          base[key] = value
        end
      end
      
      base
    end

    def diff_config(current, default)
      result = {}
      
      current.each do |key, value|
        default_key = default.key?(key.to_s) ? key.to_s : key.to_sym
        
        if default.key?(default_key)
          if value.is_a?(Hash) && default[default_key].is_a?(Hash)
            nested_diff = diff_config(value, default[default_key])
            result[key] = nested_diff unless nested_diff.empty?
          elsif value != default[default_key]
            result[key] = value
          end
        else
          result[key] = value
        end
      end
      
      result
    end
  end
end
