require_relative '../spec_helper'
begin
  require_relative '../../lib/puppet-check/regression_check'

  # once a good config is loaded, bad configs would have no effect so failures are tested first; config is also tested before compilation so that the good config can be loaded at the end and used for compilation and regression tests
  describe RegressionCheck do
    context '.config' do
      # json gem is messed up for the EOL Ruby versions
      it 'raise an appropriate error if the file is malformed' do
        expect { RegressionCheck.send(:config, "#{FIXTURES_DIR}metadata.json") }.to raise_error(OctocatalogDiff::Errors::ConfigurationFileContentError, 'Configuration must define OctocatalogDiff::Config!')
      end
      it 'loads in a good octocatalog-diff config file' do
        expect { RegressionCheck.send(:config, "#{OCTOCATALOG_DIFF_DIR}octocatalog_diff.cfg.rb") }.not_to raise_exception
      end
      it 'raises an appropriate error if the file does not exist' do
        expect { RegressionCheck.send(:config, "#{OCTOCATALOG_DIFF_DIR}does_not_exist.cfg.rb") }.to raise_error(OctocatalogDiff::Errors::ConfigurationFileNotFoundError)
      end
      it 'loads in the settings from the file correctly' do
        expect(RegressionCheck.send(:config, "#{OCTOCATALOG_DIFF_DIR}octocatalog_diff.cfg.rb")).to include(
          hiera_config: a_string_ending_with('hiera.yaml'),
          hiera_path: a_string_ending_with('hieradata'),
          fact_file: a_string_ending_with('facts.yaml'),
          puppet_binary: '/usr/local/bin/puppet'
        )
      end
    end

    context '.smoke' do
      # octocatalog-diff is returning a blank error for these tests
      unless CI_ENV
        it 'returns a pass for a successful catalog compilation' do
          expect { RegressionCheck.smoke(['good.example.com'], "#{OCTOCATALOG_DIFF_DIR}octocatalog_diff.cfg.rb") }.not_to raise_exception
        end
        it 'returns a failure for a catalog with an error' do
          expect { RegressionCheck.smoke(['does_not_exist.example.com'], "#{OCTOCATALOG_DIFF_DIR}octocatalog_diff.cfg.rb") }.to raise_error(OctocatalogDiff::Errors::CatalogError)
        end
      end
      it 'returns a failure for a good and bad catalog' do
        # compilation is stubbed so that this test is not dependent upon the local puppet installation
        allow(OctocatalogDiff::API::V1).to receive(:catalog) do |options|
          raise OctocatalogDiff::Errors::CatalogError, 'syntax error' if options[:node] == 'syntax_error.example.com'
        end

        expect { RegressionCheck.smoke(['good.example.com', 'syntax_error.example.com'], "#{OCTOCATALOG_DIFF_DIR}octocatalog_diff.cfg.rb") }.to raise_error(OctocatalogDiff::Errors::CatalogError, 'syntax error')
        expect(OctocatalogDiff::API::V1).to have_received(:catalog).twice
      end
    end

    context '.regression' do
      let(:octoconfig) { "#{OCTOCATALOG_DIFF_DIR}octocatalog_diff.cfg.rb" }
      let(:addition) { OctocatalogDiff::API::V1::Diff.new(['+', "File\f/tmp/foo", { 'type' => 'File' }, { 'file' => 'foo.pp', 'line' => 1 }]) }

      # catalog compilation is stubbed so that these tests are not dependent upon the local puppet installation
      it 'returns no differences for a node with identical catalogs' do
        allow(OctocatalogDiff::API::V1).to receive(:catalog_diff).and_return(OpenStruct.new(diffs: []))

        expect(RegressionCheck.regression(['good.example.com'], octoconfig)).to eql('good.example.com' => [])
      end
      it 'returns the differences keyed by node for nodes with differing catalogs' do
        allow(OctocatalogDiff::API::V1).to receive(:catalog_diff) do |options|
          OpenStruct.new(diffs: options[:node] == 'changed.example.com' ? [addition] : [])
        end

        node_diffs = RegressionCheck.regression(%w[good.example.com changed.example.com], octoconfig)
        expect(node_diffs.keys).to eql(%w[good.example.com changed.example.com])
        expect(node_diffs['good.example.com']).to be_empty
        expect(node_diffs['changed.example.com']).to eql([addition])
      end
      it 'passes the config file settings and the node to octocatalog-diff' do
        allow(OctocatalogDiff::API::V1).to receive(:catalog_diff).and_return(OpenStruct.new(diffs: []))

        RegressionCheck.regression(['good.example.com'], octoconfig)
        expect(OctocatalogDiff::API::V1).to have_received(:catalog_diff).with(hash_including(node: 'good.example.com', puppet_binary: '/usr/local/bin/puppet'))
      end
      it 'raises an appropriate error if a catalog fails to compile' do
        allow(OctocatalogDiff::API::V1).to receive(:catalog_diff).and_raise(OctocatalogDiff::Errors::CatalogError, 'syntax error')

        expect { RegressionCheck.regression(['syntax_error.example.com'], octoconfig) }.to raise_error(OctocatalogDiff::Errors::CatalogError, 'syntax error')
      end
    end
  end
rescue NameError
  puts 'puppet-check+rspec: octocatalog-diff is not installed, and its unit tests will be skipped'
end
