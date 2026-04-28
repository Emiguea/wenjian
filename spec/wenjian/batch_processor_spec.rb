require "spec_helper"

RSpec.describe Wenjian::BatchProcessor do
  let(:test_dir) { File.join(@tmpdir, "test_files") }
  let(:output_dir) { File.join(@tmpdir, "output") }
  
  before(:each) do
    FileUtils.mkdir_p(test_dir)
    FileUtils.mkdir_p(output_dir)
  end
  
  describe "#process" do
    it "批量转换 YAML 文件为 JSON", :tmpdir do
      # 创建测试文件
      File.write(File.join(test_dir, "file1.yaml"), <<~YAML)
        name: test1
        value: 1
      YAML
      
      File.write(File.join(test_dir, "file2.yaml"), <<~YAML)
        name: test2
        value: 2
      YAML
      
      processor = described_class.new(
        directory: test_dir,
        from_format: :yaml,
        to_format: :json,
        output_dir: output_dir,
        recursive: false
      )
      
      results = processor.process
      
      expect(results[:success].size).to eq(2)
      expect(results[:total]).to eq(2)
      
      # 验证输出文件
      output1 = File.join(output_dir, "file1.json")
      output2 = File.join(output_dir, "file2.json")
      
      expect(File.exist?(output1)).to be true
      expect(File.exist?(output2)).to be true
      
      # 验证内容
      data1 = JSON.parse(File.read(output1))
      data2 = JSON.parse(File.read(output2))
      
      expect(data1["name"]).to eq("test1")
      expect(data2["name"]).to eq("test2")
    end
    
    it "递归处理子目录", :tmpdir do
      # 创建子目录
      sub_dir = File.join(test_dir, "sub")
      FileUtils.mkdir_p(sub_dir)
      
      # 创建测试文件
      File.write(File.join(test_dir, "root.yaml"), "name: root")
      File.write(File.join(sub_dir, "nested.yaml"), "name: nested")
      
      processor = described_class.new(
        directory: test_dir,
        from_format: :yaml,
        to_format: :json,
        output_dir: output_dir,
        recursive: true
      )
      
      results = processor.process
      
      expect(results[:success].size).to eq(2)
      expect(results[:total]).to eq(2)
      
      # 验证输出文件结构
      expect(File.exist?(File.join(output_dir, "root.json"))).to be true
      expect(File.exist?(File.join(output_dir, "sub", "nested.json"))).to be true
    end
    
    it "dry-run 模式不实际写入文件", :tmpdir do
      File.write(File.join(test_dir, "test.yaml"), "name: test")
      
      processor = described_class.new(
        directory: test_dir,
        from_format: :yaml,
        to_format: :json,
        output_dir: output_dir,
        recursive: false,
        dry_run: true
      )
      
      results = processor.process
      
      expect(results[:success].size).to eq(1)
      expect(results[:total]).to eq(1)
      
      # 验证文件未实际创建
      output_file = File.join(output_dir, "test.json")
      expect(File.exist?(output_file)).to be false
    end
    
    it "使用模式匹配过滤文件", :tmpdir do
      File.write(File.join(test_dir, "config.yaml"), "name: yaml")
      File.write(File.join(test_dir, "data.json"), '{"name": "json"}')
      File.write(File.join(test_dir, "settings.toml"), 'name = "toml"')
      
      processor = described_class.new(
        directory: test_dir,
        pattern: "*.yaml",
        to_format: :json,
        output_dir: output_dir,
        recursive: false
      )
      
      results = processor.process
      
      expect(results[:total]).to eq(1)
      expect(results[:success].size).to eq(1)
      
      # 验证只有 YAML 文件被处理
      expect(File.exist?(File.join(output_dir, "config.json"))).to be true
      expect(File.exist?(File.join(output_dir, "data.json"))).to be false
    end
    
    it "在同一目录下转换文件", :tmpdir do
      File.write(File.join(test_dir, "test.yaml"), "name: test")
      
      processor = described_class.new(
        directory: test_dir,
        from_format: :yaml,
        to_format: :json,
        recursive: false
      )
      
      processor.process
      
      # 验证文件在同一目录下创建
      output_file = File.join(test_dir, "test.json")
      expect(File.exist?(output_file)).to be true
      
      # 原始文件应该保留
      expect(File.exist?(File.join(test_dir, "test.yaml"))).to be true
    end
    
    it "处理格式错误的文件", :tmpdir do
      # 创建一个无效的 YAML 文件
      File.write(File.join(test_dir, "invalid.yaml"), ": invalid: yaml: :")
      File.write(File.join(test_dir, "valid.yaml"), "name: valid")
      
      processor = described_class.new(
        directory: test_dir,
        from_format: :yaml,
        to_format: :json,
        output_dir: output_dir,
        recursive: false
      )
      
      results = processor.process
      
      expect(results[:success].size).to eq(1)
      expect(results[:failed].size).to eq(1)
      expect(results[:total]).to eq(2)
    end
  end
end
