require 'rake/task'
require_relative '../spec_helper'
require_relative '../../lib/puppet-check/cli'
require_relative '../../lib/puppet-check/tasks'

describe PuppetCheck do
  context 'executed as a system from the CLI with arguments and various files to be processed' do
    it 'outputs diagnostic results correctly after processing all of the files' do
      Dir.chdir(FIXTURES_DIR)

      # see regression_check_spec
      if CI_ENV
        expect(PuppetCheck::CLI.run(%w[-s --puppet-lint no-hard_tabs-check,no-140chars-check --rubocop Layout/LineLength,Style/Encoding --public keys/public_key.pkcs7.pem --private keys/private_key.pkcs7.pem .])).to eql(2)
      else
        expect(PuppetCheck::CLI.run(%W[-s --puppet-lint no-hard_tabs-check,no-140chars-check --rubocop Layout/LineLength,Style/Encoding --public keys/public_key.pkcs7.pem --private keys/private_key.pkcs7.pem --smoke -n good.example.com --octoconfig #{OCTOCATALOG_DIFF_DIR}octocatalog_diff.cfg.rb .])).to eql(2)
      end

      expect(PuppetCheck.files[:errors].length).to eql(12)
      expect(PuppetCheck.files[:warnings].length).to eql(13)
      expect(PuppetCheck.files[:clean].length).to eql(14)
      expect(PuppetCheck.files[:ignored].length).to eql(3)
    end
  end

  context 'executed as a system from the Rakefile with arguments and various files to be processed' do
    it 'outputs diagnostic results correctly after processing all of the files' do
      # ensure rake only checks the files inside fixtures
      Dir.chdir(FIXTURES_DIR)

      # clear out files member from previous system test
      PuppetCheck.files = {
        errors: {},
        warnings: {},
        clean: [],
        ignored: []
      }

      if Process.respond_to?(:fork)
        expect { Rake::Task[:'puppetcheck:file'].execute }.not_to raise_error
        # puppet gloabal loader reset in each forked process
        expect(PuppetCheck.files[:errors].length).to eql(10)
        expect(PuppetCheck.files[:warnings].length).to eql(6)
        expect(PuppetCheck.files[:clean].length).to eql(18)
        expect(PuppetCheck.files[:ignored].length).to eql(8)
      else
        # cannot re-use plan fixture between system tests
        expect { Rake::Task[:'puppetcheck:file'].execute }.to raise_error(ArgumentError, /Attempt to redefine entity/)
      end
    end

    it 'uses override settings and outputs diagnostic results correctly after processing all of the files' do
        # ensure rake only checks the files inside fixtures
        Dir.chdir(FIXTURES_DIR)

        # clear out files member from previous system test
        PuppetCheck.files = {
          errors: {},
          warnings: {},
          clean: [],
          ignored: []
        }

        # assign settings
        settings = { style: true }
        # see regression_check_spec
        unless CI_ENV
          settings[:smoke] = true
          settings[:octonodes] = %w[good.example.com]
          settings[:octoconfig] = "#{OCTOCATALOG_DIFF_DIR}octocatalog_diff.cfg.rb"
        end

        if Process.respond_to?(:fork)
          expect { Rake::Task[:'puppetcheck:file'].invoke(settings) }.not_to raise_error
          # puppet gloabal loader reset in each forked process
          expect(PuppetCheck.files[:errors].length).to eql(10)
          expect(PuppetCheck.files[:warnings].length).to eql(12)
          expect(PuppetCheck.files[:clean].length).to eql(12)
          expect(PuppetCheck.files[:ignored].length).to eql(8)
        else
          # cannot re-use plan fixture between system tests
          expect { Rake::Task[:'puppetcheck:file'].invoke(settings) }.to raise_error(ArgumentError, /Attempt to redefine entity/)
        end
    end
  end
end
