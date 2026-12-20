require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class OriginTest < Minitest::Test
        def test_exact_host_does_not_match_subdomains_or_lookalikes
          origin = Origin.new('img.example.net')

          assert origin.allows?(Source.new('https://IMG.example.net/a.jpg'))
          refute origin.allows?(Source.new('https://cdn.img.example.net/a.jpg'))
          refute origin.allows?(Source.new('https://img.example.net.example.org/a.jpg'))
          refute origin.allows?(Source.new('https://evilimg.example.net/a.jpg'))
        end

        def test_wildcard_matches_the_domain_and_its_subdomains_only
          origin = Origin.new('*.example.net')

          assert origin.allows?(Source.new('https://example.net/a.jpg'))
          assert origin.allows?(Source.new('https://a.b.example.net/a.jpg'))
          refute origin.allows?(Source.new('https://badexample.net/a.jpg'))
          refute origin.allows?(Source.new('https://example.net.example.org/a.jpg'))
        end

        def test_path_prefix_must_match_whole_segments_after_decoding
          origin = Origin.new('img.example.net/uploads')

          assert origin.allows?(Source.new('https://img.example.net/uploads'))
          assert origin.allows?(Source.new('https://img.example.net/uploads/a.jpg'))
          assert origin.allows?(Source.new('https://img.example.net/%75ploads/a.jpg'))
          refute origin.allows?(Source.new('https://img.example.net/uploads-private/a.jpg'))
          refute origin.allows?(Source.new('https://img.example.net/private/uploads/a.jpg'))
        end

        def test_relative_sources_never_match_a_remote_rule
          refute Origin.new('img.example.net').allows?(Source.new('/uploads/a.jpg'))
        end

        def test_malformed_rules_are_rejected
          ['https://img.example.net', 'img.example.net:8443', 'img.example.net/a?b=1', '*', '*img.example.net',
           'img.example.net/../x', '', nil].each do |rule|
            assert_raises(ConfigurationError, "expected #{rule.inspect} to be rejected") { Origin.new(rule) }
          end
        end
      end
    end
  end
end
