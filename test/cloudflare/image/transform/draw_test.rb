require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class DrawTest < Minitest::Test
        def test_overlay_crop_can_be_positioned
          options = Options.normalize(draw: [{url: '/a.png', fit: :aspect_crop, gravity: {x: 0.5, y: 0}},
                                             {url: '/b.png', fit: :cover, gravity: :left}])

          assert_equal 'draw=((url=/a.png,fit=aspect-crop,gravity=(x=0.5,y=0)),(url=/b.png,fit=cover,gravity=left))',
                       Options.serialize(options)
          assert_raises(InvalidOptionError) { Options.normalize(draw: [{url: '/a.png', gravity: 'left,width=1'}]) }
        end

        def test_unset_overlay_positions_do_not_count_as_set
          options = Options.normalize(draw: [{url: '/a%20b.png', left: 1, right: nil}])

          assert_equal 'draw=((url=/a%20b.png,left=1))', Options.serialize(options)
        end

        def test_overlay_urls_keep_underscores
          options = Options.normalize(draw: [{url: 'https://example.com/my_logo.png'}])

          assert_equal 'draw=((url=https://example.com/my_logo.png))', Options.serialize(options)
        end

        def test_overlay_urls_are_percent_encoded_like_sources
          options = Options.normalize(draw: [{url: "/my logo \u00e9.png"}, {url: 'https://example.com/a b.png'}])

          assert_equal 'draw=((url=/my%20logo%20%C3%A9.png),(url=https://example.com/a%20b.png))',
                       Options.serialize(options)
        end

        def test_overlay_urls_cannot_point_into_cdn_cgi
          urls = %w[/cdn-cgi/image/width=5/l.png /CDN-CGI//trace https://example.com/cdn-cgi/image/width=5/l.png]

          (urls + urls.map(&:to_sym)).each do |url|
            assert_raises(InvalidOptionError, "expected #{url.inspect} to be rejected") do
              Options.normalize(draw: [{url: url}])
            end
          end
        end

        def test_overlay_urls_cannot_contain_raw_backslashes_fragments_or_control_characters
          ['/a\\b.png', '/a#b.png', "/a\nb.png", 'https://example.com/a\\b.png'].each do |url|
            assert_raises(InvalidOptionError, "expected #{url.inspect} to be rejected") do
              Options.normalize(draw: [{url: url}])
            end
          end
        end

        def test_overlay_urls_cannot_hide_separators_or_dots_behind_percent_encoding
          ['/a/%2E%2e/b.png', '/a%2Fb.png', '/a%2Cwidth.png', '/a%29.png', '/a%3D.png', '/a%00.png', '/a%zz.png',
           '/a%252e/b.png'].each do |url|
            assert_raises(InvalidOptionError, "expected #{url.inspect} to be rejected") do
              Options.normalize(draw: [{url: url}])
            end
          end
        end

        def test_overlay_paths_must_be_unambiguous_like_source_paths
          ['/./a.png', '/a/./b.png', '/./cdn-cgi/image/x', '/https://evil.example/x.png',
           'https://example.com/https://evil.example/x.png'].each do |url|
            assert_raises(InvalidOptionError, "expected #{url.inspect} to be rejected") do
              Options.normalize(draw: [{url: url}])
            end
          end
          assert_equal 'draw=((url=/a.b/c.png))', Options.serialize(Options.normalize(draw: [{url: '/a.b/c.png'}]))
        end

        def test_overlay_url_errors_name_the_problem
          {
            '/a.png?x=1' => 'query string', '/a,b.png' => 'commas', '/a;b.png' => 'semicolons',
            '//evil.example/a.png' => '"//" prefix', 'https://u@evil.example/a.png' => 'credentials',
            '/100%.png' => 'not part of an encoded byte', '/a%2Fb.png' => 'encoded dots'
          }.each do |url, expected|
            error = assert_raises(InvalidOptionError) { Options.normalize(draw: [{url: url}]) }
            assert_includes error.message, expected
          end
        end

        def test_invalid_overlays_are_rejected
          [
            {draw: []}, {draw: [{width: 5}]}, {draw: [{url: '/a.png', left: 1, right: 2}]},
            {draw: [{url: 'https://x.test/a.png,width=1'}]}, {draw: [{url: '/../a.png'}]},
            {draw: [{url: '//evil.example/a.png'}]}, {draw: [{url: 'https://trusted.example@evil.example/a.png'}]},
            {draw: [{url: 'https:///a.png'}]}, {draw: [{url: '/a.png', width: 0}]},
            {draw: [{url: '/a.png', height: '0p'}]}
          ].each do |value|
            assert_raises(InvalidOptionError, "expected #{value.inspect} to be rejected") { Options.normalize(value) }
          end
        end
      end
    end
  end
end
