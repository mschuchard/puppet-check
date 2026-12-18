begin
  # temporarily supress warning messages for octocatalog-diff redefining puppet constants and then reactivate
  $VERBOSE = nil
  require 'octocatalog-diff'
  $VERBOSE = false

  # executes smoke and regression tests on catalogs
  class RegressionCheck
    # smoke testing
    def self.smoke(interface_nodes, octoconfig)
      options = config(octoconfig)
      nodes = options.key?(:node) ? [options[:node]] : interface_nodes
      nodes.each do |node|
        options[:node] = node
        OctocatalogDiff::API::V1.catalog(options)
      end
    end

    # regression testing
    def self.regression(interface_nodes, octoconfig)
      options = config(octoconfig)
      nodes = options.key?(:node) ? [options[:node]] : interface_nodes
      # compute the catalog differences for each node, and return them keyed by node
      nodes.to_h { |node| [node, OctocatalogDiff::API::V1.catalog_diff(options.merge(node: node)).diffs] }
    end

    # config file loading
    private_class_method def self.config(octoconfig)
      # test mode raises an error for a missing config file instead of silently returning empty settings
      OctocatalogDiff::API::V1.config(filename: octoconfig, test: true)
    end
  end
rescue LoadError
  warn 'puppet-check: octocatalog-diff is not installed, and therefore the regression checks will be skipped'
  $VERBOSE = false
end
