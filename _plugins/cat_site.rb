# frozen_string_literal: true
# 우아동물병원: 상호·인허가일 기준 유형 × 지역 목록 페이지
require_relative 'cat_pages'

module WooaCatSite
  # key => [slug, 표시명, 판별 람다(name, 인허가일)]
  KINDS = {
    '24h' => ['24h', '24시 동물병원', ->(n, _) { n =~ /24/ }],
    'center' => ['medical-center', '동물의료센터·메디컬센터', ->(n, _) { n =~ /의료센터|메디컬|메디칼/ }],
    'cat' => ['cat', '고양이 동물병원', ->(n, _) { n =~ /고양이|캣|cat/i }],
    'new' => ['new', '새로 문 연 동물병원', ->(_, d) { d >= '2023-01-01' }],
    'long' => ['long-running', '20년 넘은 동물병원', ->(_, d) { !d.empty? && d <= '2006-12-31' }]
  }.freeze

  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      path = File.join(site.source, '_rawdata/vet.json')
      return unless File.exist?(path)

      hub = File.join(site.source, '_rawdata/hub_items.json')
      places = File.exist?(hub) ? JSON.parse(File.read(hub, encoding: 'utf-8')).to_h { |i| [i['slug'], i] } : {}
      rows = JSON.parse(File.read(path, encoding: 'utf-8')).reject { |v| v['slug'].to_s.empty? }
      items = rows.map do |v|
        place = places[v['slug']] || {}
        date = v['permitDate'].to_s
        { name: v['storeName'], url: "/vet/#{v['slug']}/",
          cats: KINDS.filter_map { |key, (_, _, test)| key if test.call(v['storeName'].to_s, date) },
          sido: v['doShort'].to_s, city: v['sigungu'].to_s, dong: place['dong'].to_s, addr: v['addr'],
          phone: place['tel'].to_s, sub: '', extra: date.empty? ? '' : "인허가 #{date}", date: date }
      end

      builder = WooaCat::Builder.new(site, items, conf)
      n = builder.build
      site.pages.each do |page|
        layout = page.data['layout']
        sido = page.data['doShort'] || page.data['sido'] || page.data['do_name']
        next unless sido && %w[region hub_sg hub_dong].include?(layout)

        city = layout == 'region' ? nil : page.data['sigungu']
        dong = layout == 'hub_dong' ? page.data['dong'] : nil
        page.data['catLinks'] = builder.links_for(sido, city, dong)
      end
      Jekyll.logger.info 'CatGenerator:', "동물병원 유형×지역 페이지 #{n}개"
    end

    private

    def conf
      {
        slugs: KINDS.to_h { |c, v| [c, v[0]] },
        labels: KINDS.to_h { |c, v| [c, v[1]] },
        title_tail: '위치·전화번호',
        index_title: '유형별 동물병원 찾기',
        index_lead: '24시, 의료센터, 고양이 병원, 새로 문 연 곳처럼 유형을 고르면 지역별 동물병원을 볼 수 있습니다.',
        source: '동물병원 인허가 공공데이터의 영업 중인 업소입니다. 유형은 상호와 인허가일로 나눈 것이므로 야간 진료와 진료 과목은 반드시 전화로 확인하세요.',
        stats: method(:stats),
        faq: [
          ['밤에 급하면 어떻게 해야 하나요?', '상호에 24시가 있어도 시간대에 따라 수의사가 없을 수 있습니다. 출발하기 전에 전화로 야간 진료가 가능한지 확인하세요.'],
          ['진료비는 병원마다 다른가요?', '동물병원 진료비는 병원마다 다릅니다. 주요 진료 항목 가격은 병원 게시물이나 농림축산식품부 공개 자료로 확인할 수 있습니다.']
        ]
      }
    end

    def stats(list, _kind)
      dated = list.reject { |i| i[:date].empty? }
      return '' if dated.empty?

      newest = dated.max_by { |i| i[:date] }
      oldest = dated.min_by { |i| i[:date] }
      lines = ["가장 최근에 인허가된 곳: #{newest[:name]} (#{newest[:date]})"]
      lines << "가장 오래된 곳: #{oldest[:name]} (#{oldest[:date]})" if dated.size > 1
      %(<ul class="hub-facts">#{lines.map { |l| "<li>#{WooaHub.h(l)}</li>" }.join}</ul>)
    end
  end
end
