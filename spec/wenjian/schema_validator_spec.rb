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

  def create_validator(schema_content)
    File.write(schema_path, schema_content)
    described_class.new(schema_path)
  end

  describe "#validate" do
    context "类型校验" do
      it "校验字符串类型", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            name:
              type: string
        YAML

        expect(validator.validate("name" => "test")[:valid]).to be true
        result = validator.validate("name" => 123)
        expect(result[:valid]).to be false
        expect(result[:errors].first).to include("类型错误")
      end

      it "校验整数类型", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            port:
              type: integer
        YAML

        expect(validator.validate("port" => 8080)[:valid]).to be true
        expect(validator.validate("port" => "8080")[:valid]).to be false
      end

      it "校验布尔类型", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            enabled:
              type: boolean
        YAML

        expect(validator.validate("enabled" => true)[:valid]).to be true
        expect(validator.validate("enabled" => "true")[:valid]).to be false
      end

      it "校验数组类型", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            tags:
              type: array
        YAML

        expect(validator.validate("tags" => ["a", "b"])[:valid]).to be true
        expect(validator.validate("tags" => "not array")[:valid]).to be false
      end

      it "校验对象类型", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            database:
              type: object
        YAML

        expect(validator.validate("database" => { "host" => "localhost" })[:valid]).to be true
        expect(validator.validate("database" => "not object")[:valid]).to be false
      end
    end

    context "必填字段校验" do
      let(:required_schema) do
        <<~YAML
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
      end

      let(:validator) { create_validator(required_schema) }

      it "校验必填字段存在", :tmpdir do
        result = validator.validate("name" => "test", "version" => "1.0.0")
        expect(result[:valid]).to be true
      end

      it "校验缺少必填字段", :tmpdir do
        result = validator.validate("name" => "test")
        expect(result[:valid]).to be false
        expect(result[:errors].first).to include("缺少必填字段")
      end
    end

    context "嵌套对象校验" do
      let(:nested_schema) do
        <<~YAML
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
      end

      let(:validator) { create_validator(nested_schema) }

      it "校验嵌套对象字段", :tmpdir do
        result = validator.validate("database" => { "host" => "localhost", "port" => 5432 })
        expect(result[:valid]).to be true

        result = validator.validate("database" => { "port" => 5432 })
        expect(result[:valid]).to be false
        expect(result[:errors].first).to include("缺少必填字段")
      end
    end

    context "数组项校验" do
      let(:array_items_schema) do
        <<~YAML
          type: object
          properties:
            tags:
              type: array
              items:
                type: string
        YAML
      end

      let(:validator) { create_validator(array_items_schema) }

      it "校验数组中每个项的类型", :tmpdir do
        expect(validator.validate("tags" => ["ruby", "config"])[:valid]).to be true
        expect(validator.validate("tags" => ["ruby", 123])[:valid]).to be false
      end
    end

    context "字符串长度校验" do
      it "校验最小长度", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            name:
              type: string
              minLength: 3
        YAML

        expect(validator.validate("name" => "test")[:valid]).to be true
        expect(validator.validate("name" => "ab")[:valid]).to be false
      end

      it "校验最大长度", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            name:
              type: string
              maxLength: 10
        YAML

        expect(validator.validate("name" => "test")[:valid]).to be true
        expect(validator.validate("name" => "a" * 11)[:valid]).to be false
      end
    end

    context "数值范围校验" do
      it "校验最小值", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            port:
              type: integer
              minimum: 1024
        YAML

        expect(validator.validate("port" => 8080)[:valid]).to be true
        expect(validator.validate("port" => 80)[:valid]).to be false
      end

      it "校验最大值", :tmpdir do
        validator = create_validator(<<~YAML)
          type: object
          properties:
            port:
              type: integer
              maximum: 65535
        YAML

        expect(validator.validate("port" => 8080)[:valid]).to be true
        expect(validator.validate("port" => 70000)[:valid]).to be false
      end
    end

    context "枚举值校验" do
      let(:enum_schema) do
        <<~YAML
          type: object
          properties:
            environment:
              type: string
              enum:
                - development
                - test
                - production
        YAML
      end

      let(:validator) { create_validator(enum_schema) }

      it "校验枚举值", :tmpdir do
        expect(validator.validate("environment" => "development")[:valid]).to be true
        expect(validator.validate("environment" => "staging")[:valid]).to be false
      end
    end
  end
end
