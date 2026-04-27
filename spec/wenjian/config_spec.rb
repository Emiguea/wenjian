require "spec_helper"

RSpec.describe Wenjian::Config do
  let(:config_path) { File.join(@tmpdir, "test_config.yaml") }
  
  describe "初始化" do
    it "使用默认配置", :tmpdir do
      config = described_class.new(config_path)
      expect(config.get("indent")).to eq(2)
      expect(config.get("pretty_print")).to be true
    end
    
    it "加载现有配置文件", :tmpdir do
      File.write(config_path, <<~YAML)
        indent: 4
        default_format: json
      YAML
      
      config = described_class.new(config_path)
      expect(config.get("indent")).to eq(4)
      expect(config.get("default_format")).to eq("json")
    end
  end
  
  describe "#get" do
    it "获取顶层配置项", :tmpdir do
      config = described_class.new(config_path)
      expect(config.get("indent")).to eq(2)
    end
    
    it "获取嵌套配置项", :tmpdir do
      File.write(config_path, <<~YAML)
        mappings:
          source_field: target_field
      YAML
      
      config = described_class.new(config_path)
      expect(config.get("mappings.source_field")).to eq("target_field")
    end
    
    it "对不存在的配置项返回 nil", :tmpdir do
      config = described_class.new(config_path)
      expect(config.get("nonexistent")).to be_nil
    end
  end
  
  describe "#set" do
    it "设置顶层配置项", :tmpdir do
      config = described_class.new(config_path)
      config.set("indent", 4)
      expect(config.get("indent")).to eq(4)
    end
    
    it "设置嵌套配置项", :tmpdir do
      config = described_class.new(config_path)
      config.set("mappings.new_field", "new_value")
      expect(config.get("mappings.new_field")).to eq("new_value")
    end
    
    it "保存配置到文件", :tmpdir do
      config = described_class.new(config_path)
      config.set("indent", 4)
      config.set("default_format", "json")
      
      # 重新加载配置
      new_config = described_class.new(config_path)
      expect(new_config.get("indent")).to eq(4)
      expect(new_config.get("default_format")).to eq("json")
    end
  end
  
  describe "#unset" do
    it "删除配置项", :tmpdir do
      File.write(config_path, <<~YAML)
        indent: 4
        custom_key: custom_value
      YAML
      
      config = described_class.new(config_path)
      config.unset("custom_key")
      expect(config.get("custom_key")).to be_nil
    end
  end
  
  describe "#all" do
    it "返回所有配置", :tmpdir do
      config = described_class.new(config_path)
      all_config = config.all
      expect(all_config).to be_a(Hash)
      expect(all_config["indent"]).to eq(2)
    end
  end
  
  describe "#[] 和 #[]=" do
    it "使用数组语法访问配置", :tmpdir do
      config = described_class.new(config_path)
      expect(config["indent"]).to eq(2)
      
      config["indent"] = 4
      expect(config["indent"]).to eq(4)
    end
  end
end
