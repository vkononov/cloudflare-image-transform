require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class SourceTest < Minitest::Test
        def test_url_is_canonical_and_keeps_existing_escapes
          assert_equal 'https://img.example.net/uploads/a%20b%C3%A9.jpg?variant=1&n=%2F',
                       Source.new("https://IMG.example.net/uploads/a b\u00e9.jpg?variant=1&n=%2F").url
        end

        def test_relative_paths_stay_relative_unless_a_default_host_is_given
          source = Source.new('/uploads/photo.jpg?v=2')

          assert_equal '/uploads/photo.jpg?v=2', source.url
          assert_equal 'https://app.example.org/uploads/photo.jpg?v=2', source.url(default_host: 'app.example.org')
          assert_equal 'https://img.example.net/', Source.new('https://img.example.net').url(default_host: 'x.org')
        end

        def test_sources_that_could_be_read_as_something_else_are_rejected
          [
            'photo.jpg', 'http://example.net/a.jpg', 'ftp://example.net/a.jpg', 'https://user@example.net/a.jpg',
            'https://example.net:8443/a.jpg', 'https://example.net/a.jpg#frag', "/a.jpg\n", '//example.net/a.jpg',
            '/%2f/example.net/a.jpg', '/uploads/../private.jpg', '/uploads/%2e%2e/private.jpg',
            '/uploads/%252e%252e/private.jpg', '/uploads\\..\\private.jpg', '/https://other.example/a.jpg',
            '/https:/other.example/a.jpg', nil, 42, :'/a.jpg'
          ].each do |value|
            assert_raises(InvalidSourceError, "expected #{value.inspect} to be rejected") { Source.new(value) }
          end
        end

        def test_a_url_inside_a_later_path_segment_is_allowed
          assert_equal '/uploads/https://other.example/a.jpg', Source.new('/uploads/https://other.example/a.jpg').url
        end
      end
    end
  end
end
