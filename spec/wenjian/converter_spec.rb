require "spec_helper"

RSpec.describe Wenjian::Converter do
  let(:converter) { described_class.new }
  
  describe "#detect_format" do
    it "识别 YAML 文件", :tmpdir do
      file = File.join(@tmpdir, "test.yaml")
      File.write(file, "key: value")
      expect(converter.detect_format(file)).to eq(:yaml)
    end
    
    it "识别 JSON 文件", :tmpdir do
      file = File.join(@tmpdir, "test.json")
      File.write(file, '{"key": "value"}')
      expect(converter.detect_format(file)).to eq(:json)
    end
    
    it "识别 TOML 文件", :tmpdir do
      file = File.join(@tmpdir, "test.toml")
      File.write(file, 'key = "value"')
      expect(converter.detect_format(file)).to eq(:toml)
    end
    
    it "识别 INI 文件", :tmpdir do
      file = File.join(@tmpdir, "test.ini")
      File.write(file, "[section]\nkey = value")
      expect(converter.detect_format(file)).to eq(:ini)
    end
    
    it "识别 .yml 为 YAML", :tmpdir do
      file = File.join(@tmpdir, "test.yml")
      File.write(file, "key: value")
      expect(converter.detect_format(file)).to eq(:yaml)
    end
  end
  
  describe "#parse and #generate" do
    let(:test_data) { { "name" => "test", "value" => 123, "enabled" => true } }
    
    it "YAML 格式往返转换" do
      yaml_content = converter.generate(test_data, :yaml)
      parsed = converter.parse(yaml_content, :yaml)
      expect(parsed).to eq(test_data)
    end
    
    it "JSON 格式往返转换" do
      json_content = converter.generate(test_data, :json)
      parsed = converter.parse(json_content, :json)
      expect(parsed).to eq(test_data)
    end
    
    it "TOML 格式往返转换" do
      toml_data = { "section" => test_data }
      toml_content = converter.generate(toml_data, :toml)
      parsed = converter.parse(toml_content, :toml)
      expect(parsed).to eq(toml_data)
    end
    
    it "INI 格式往返转换" do
      ini_data = { "section" => test_data }
      ini_content = converter.generate(ini_data, :ini)
      parsed = converter.parse(ini_content, :ini)
      expect(parsed).to eq(ini_data)
    end
  end
  
  describe "#convert" do
    let(:yaml_content) { "name: test\nvalue: 123" }
    
    it "YAML 转 JSON" do
      result = converter.convert(yaml_content, :yaml, :json)
      parsed = converter.parse(result, :json)
      expect(parsed).to eq("name" => "test", "value" => 123)
    end
    
    it "JSON 转 YAML" do
      json_content = '{"name": "test", "value": 123}'
      result = converter.convert(json_content, :json, :yaml)
      parsed = converter.parse(result, :yaml)
      expect(parsed).to eq("name" => "test", "value" => 123)
    end
  end
  
  describe "#convert_file" do
    it "转换文件格式", :tmpdir do
      input = File.join(@tmpdir, "input.yaml")
      output = File.join(@tmpdir, "output.json")
      
      File.write(input, "name: test\nvalue: 123")
      converter.convert_file(input, output)
      
      result = converter.parse_file(output, :json)
      expect(result).to eq("name" => "test", "value" => 123)
    end
  end
end
