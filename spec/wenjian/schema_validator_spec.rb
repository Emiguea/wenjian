require "spec_helper"

RSpec.describe Wenjian::SchemaValidator do
  let(:valid_data) do
    {
      "name" => "test-app",
      "version" => "1.0.0",
      "port" => 8080,
      "enabled" => true,
      "tags" => ["ruby", "config"],
      "database" => {
        "host" => "localhost",
        "port" => 5432
      }
    }
  end
  
  let(:schema_path) { File.join(@tmpdir, "schema.yaml") }
  
  describe "#validate" do
    context "类型校验" do
      it "校验字符串类型", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            name:
              type: string
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("name" => "test")
        expect(result[:valid]).to be true
        
        result = validator.validate("name" => 123)
        expect(result[:valid]).to be false
        expect(result[:errors].first).to include("类型错误")
      end
      
      it "校验整数类型", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            port:
              type: integer
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("port" => 8080)
        expect(result[:valid]).to be true
        
        result = validator.validate("port" => "8080")
        expect(result[:valid]).to be false
      end
      
      it "校验布尔类型", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            enabled:
              type: boolean
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("enabled" => true)
        expect(result[:valid]).to be true
        
        result = validator.validate("enabled" => "true")
        expect(result[:valid]).to be false
      end
      
      it "校验数组类型", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            tags:
              type: array
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("tags" => ["a", "b"])
        expect(result[:valid]).to be true
        
        result = validator.validate("tags" => "not array")
        expect(result[:valid]).to be false
      end
      
      it "校验对象类型", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            database:
              type: object
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("database" => { "host" => "localhost" })
        expect(result[:valid]).to be true
        
        result = validator.validate("database" => "not object")
        expect(result[:valid]).to be false
      end
    end
    
    context "必填字段校验" do
      it "校验必填字段存在", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          required:
            - name
            - version
          properties:
            name:
              type: string
            version:
              type: string
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("name" => "test", "version" => "1.0.0")
        expect(result[:valid]).to be true
      end
      
      it "校验缺少必填字段", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          required:
            - name
            - version
          properties:
            name:
              type: string
            version:
              type: string
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("name" => "test")
        expect(result[:valid]).to be false
        expect(result[:errors].first).to include("缺少必填字段")
      end
    end
    
    context "嵌套对象校验" do
      it "校验嵌套对象字段", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            database:
              type: object
              required:
                - host
              properties:
                host:
                  type: string
                port:
                  type: integer
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("database" => { "host" => "localhost", "port" => 5432 })
        expect(result[:valid]).to be true
        
        result = validator.validate("database" => { "port" => 5432 })
        expect(result[:valid]).to be false
        expect(result[:errors].first).to include("缺少必填字段")
      end
    end
    
    context "数组项校验" do
      it "校验数组中每个项的类型", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            tags:
              type: array
              items:
                type: string
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("tags" => ["ruby", "config"])
        expect(result[:valid]).to be true
        
        result = validator.validate("tags" => ["ruby", 123])
        expect(result[:valid]).to be false
      end
    end
    
    context "字符串长度校验" do
      it "校验最小长度", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            name:
              type: string
              minLength: 3
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("name" => "test")
        expect(result[:valid]).to be true
        
        result = validator.validate("name" => "ab")
        expect(result[:valid]).to be false
      end
      
      it "校验最大长度", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            name:
              type: string
              maxLength: 10
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("name" => "test")
        expect(result[:valid]).to be true
        
        result = validator.validate("name" => "a" * 11)
        expect(result[:valid]).to be false
      end
    end
    
    context "数值范围校验" do
      it "校验最小值", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            port:
              type: integer
              minimum: 1024
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("port" => 8080)
        expect(result[:valid]).to be true
        
        result = validator.validate("port" => 80)
        expect(result[:valid]).to be false
      end
      
      it "校验最大值", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            port:
              type: integer
              maximum: 65535
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("port" => 8080)
        expect(result[:valid]).to be true
        
        result = validator.validate("port" => 70000)
        expect(result[:valid]).to be false
      end
    end
    
    context "枚举值校验" do
      it "校验枚举值", :tmpdir do
        File.write(schema_path, <<~YAML)
          type: object
          properties:
            environment:
              type: string
              enum:
                - development
                - test
                - production
        YAML
        
        validator = described_class.new(schema_path)
        result = validator.validate("environment" => "development")
        expect(result[:valid]).to be true
        
        result = validator.validate("environment" => "staging")
        expect(result[:valid]).to be false
      end
    end
  end
end
