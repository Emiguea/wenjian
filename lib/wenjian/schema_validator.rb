require "psych"

module Wenjian
  class SchemaValidator
    SUPPORTED_TYPES = [:string, :integer, :number, :boolean, :array, :object, :null].freeze

    attr_reader :schema

    def initialize(schema_path)
      @schema = load_schema(schema_path)
    end

    def validate(data)
      errors = []
      validate_object(data, @schema, "", errors)
      
      {
        valid: errors.empty?,
        errors: errors
      }
    end

    private

    def load_schema(schema_path)
      content = File.read(schema_path)
      ext = File.extname(schema_path).downcase
      
      if [".yaml", ".yml"].include?(ext)
        Psych.safe_load(content, permitted_classes: [Symbol])
      elsif ext == ".json"
        require "oj"
        Oj.load(content)
      else
        # 尝试两种格式
        begin
          Oj.load(content)
        rescue
          Psych.safe_load(content, permitted_classes: [Symbol])
        end
      end
    end

    def validate_object(data, schema, path, errors)
      return unless schema.is_a?(Hash)
      
      # 校验类型
      if schema["type"]
        unless valid_type?(data, schema["type"])
          errors << "#{path.empty? ? "根对象" : path}: 类型错误，期望 #{schema["type"]}，实际 #{get_type_name(data)}"
          return
        end
      end
      
      # 校验必填字段
      if schema["required"] && data.is_a?(Hash)
        schema["required"].each do |field|
          field_name = field.to_s
          unless data.key?(field_name) || data.key?(field_name.to_sym)
            errors << "#{path.empty? ? "根对象" : path}: 缺少必填字段 '#{field_name}'"
          end
        end
      end
      
      # 校验属性
      if schema["properties"] && data.is_a?(Hash)
        schema["properties"].each do |field, field_schema|
          field_name = field.to_s
          field_value = data[field_name] || data[field_name.to_sym]
          field_path = path.empty? ? field_name : "#{path}.#{field_name}"
          
          # 如果字段存在或非必填但有值，进行校验
          if data.key?(field_name) || data.key?(field_name.to_sym)
            validate_object(field_value, field_schema, field_path, errors)
          end
        end
      end
      
      # 校验数组项
      if schema["items"] && data.is_a?(Array)
        data.each_with_index do |item, index|
          item_path = "#{path}[#{index}]"
          validate_object(item, schema["items"], item_path, errors)
        end
      end
      
      # 校验枚举值
      if schema["enum"]
        unless schema["enum"].include?(data)
          errors << "#{path.empty? ? "根对象" : path}: 值不在允许的枚举范围内，允许的值: #{schema["enum"].join(", ")}"
        end
      end
      
      # 校验字符串长度
      if schema["type"] == "string" && data.is_a?(String)
        if schema["minLength"] && data.length < schema["minLength"]
          errors << "#{path.empty? ? "根对象" : path}: 字符串长度不足，最小长度: #{schema["minLength"]}"
        end
        if schema["maxLength"] && data.length > schema["maxLength"]
          errors << "#{path.empty? ? "根对象" : path}: 字符串长度超出限制，最大长度: #{schema["maxLength"]}"
        end
      end
      
      # 校验数值范围
      if (schema["type"] == "integer" || schema["type"] == "number") && (data.is_a?(Numeric))
        if schema["minimum"] && data < schema["minimum"]
          errors << "#{path.empty? ? "根对象" : path}: 数值小于最小值 #{schema["minimum"]}"
        end
        if schema["maximum"] && data > schema["maximum"]
          errors << "#{path.empty? ? "根对象" : path}: 数值大于最大值 #{schema["maximum"]}"
        end
      end
      
      # 校验数组长度
      if schema["type"] == "array" && data.is_a?(Array)
        if schema["minItems"] && data.size < schema["minItems"]
          errors << "#{path.empty? ? "根对象" : path}: 数组元素不足，最小数量: #{schema["minItems"]}"
        end
        if schema["maxItems"] && data.size > schema["maxItems"]
          errors << "#{path.empty? ? "根对象" : path}: 数组元素超出限制，最大数量: #{schema["maxItems"]}"
        end
      end
    end

    def valid_type?(data, expected_type)
      expected_types = Array(expected_type).map(&:to_s)
      
      expected_types.any? do |type|
        case type
        when "string" then data.is_a?(String)
        when "integer" then data.is_a?(Integer)
        when "number" then data.is_a?(Numeric)
        when "boolean" then data == true || data == false
        when "array" then data.is_a?(Array)
        when "object" then data.is_a?(Hash)
        when "null" then data.nil?
        else false
        end
      end
    end

    def get_type_name(data)
      case data
      when String then "string"
      when Integer then "integer"
      when Float then "number"
      when TrueClass, FalseClass then "boolean"
      when Array then "array"
      when Hash then "object"
      when NilClass then "null"
      else data.class.name.downcase
      end
    end
  end
end
