require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class SourceTest < Minitest::Test
        def test_url_is_canonical_and_keeps_existing_escapes
          assert_equal 'https://img.example.net/uploads/a%20b%C3%A9.jpg?variant=1&n=%2F',
                       Source.new("https://IMG.example.net/uploads/a b\u00e9.jpg?variant=1&n=%2F").url
        end

        def test_a_transform_url_is_reserved_on_every_host_but_other_cdn_cgi_paths_are_not
          [
            'https://other.example/cdn-cgi/image/width=1/a.jpg', 'https://other.example/CDN-CGI/image/width=1/a.jpg',
            'https://other.example/cdn-cgi%2Fimage/width=1/a.jpg', 'https://other.example/cdn-cgi;x/image/width=1/a.jpg',
            'https://other.example/cdn-cgi/image;x/width=1/a.jpg', 'https://other.example/cdn-cgi//image/width=1/a.jpg'
          ].each { |value| assert_predicate Source.new(value), :reserved?, value }

          refute_predicate Source.new('https://other.example/cdn-cgi/trace'), :reserved?
          refute_predicate Source.new('https://other.example/uploads/cdn-cgi/image/a.jpg'), :reserved?
        end

        def test_relative_paths_stay_relative
          assert_equal '/uploads/photo.jpg?v=2', Source.new('/uploads/photo.jpg?v=2').url
          assert_equal 'https://img.example.net/', Source.new('https://img.example.net').url
        end

        def test_sources_that_could_be_read_as_something_else_are_rejected
          [
            'photo.jpg', 'http://example.net/a.jpg', 'ftp://example.net/a.jpg', 'https://user@example.net/a.jpg',
            'https://example.net:8443/a.jpg', 'https://example.net/a.jpg#frag', "/a.jpg\n", '//example.net/a.jpg',
            '/%2f/example.net/a.jpg', '/uploads/../private.jpg', '/uploads/%2e%2e/private.jpg',
            '/uploads/%252e%252e/private.jpg', '/uploads\\..\\private.jpg', '/https://other.example/a.jpg',
            '/https:/other.example/a.jpg', '/uploads/..;/private.jpg', '/uploads/%2e%2e;x=1/private.jpg',
            nil, 42, :'/a.jpg'
          ].each do |value|
            assert_raises(InvalidSourceError, "expected #{value.inspect} to be rejected") { Source.new(value) }
          end
        end

        def test_a_colon_outside_a_scheme_like_first_segment_is_allowed
          assert_equal '/:camera:/x.jpg', Source.new('/:camera:/x.jpg').url
          assert_equal '/1:b', Source.new('/1:b').url
        end

        def test_errors_name_the_real_cause_and_show_the_input
          {
            'https://é.com/a.jpg' => 'ASCII hostname',
            'https://example.net./a.jpg' => 'ASCII hostname',
            'https://my_host.example/a.jpg' => 'ASCII hostname',
            'photo.jpg' => 'root-relative',
            '/uploads/../a.jpg' => 'dot segments',
            '/https://x.example/a.jpg' => 'URL scheme'
          }.each do |value, cause|
            error = assert_raises(InvalidSourceError) { Source.new(value) }
            assert_includes error.message, cause
            assert_includes error.message, value.inspect
          end
        end

        def test_long_inputs_are_truncated_in_errors
          error = assert_raises(InvalidSourceError) { Source.new("https://é.com/#{'a' * 500}") }
          assert_operator error.message.length, :<, 300
        end

        def test_a_url_inside_a_later_path_segment_is_allowed
          assert_equal '/uploads/https://other.example/a.jpg', Source.new('/uploads/https://other.example/a.jpg').url
        end
      end
    end
  end
end
