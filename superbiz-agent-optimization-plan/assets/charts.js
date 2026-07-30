// SuperBizAgent 优化方案 - 图表逻辑
(function () {
  var style = getComputedStyle(document.documentElement);
  var accent = style.getPropertyValue('--accent').trim();
  var accent2 = style.getPropertyValue('--accent2').trim();
  var ink = style.getPropertyValue('--ink').trim();
  var muted = style.getPropertyValue('--muted').trim();
  var rule = style.getPropertyValue('--rule').trim();
  var bg2 = style.getPropertyValue('--bg2').trim();

  // 通用 tooltip
  var baseTooltip = {
    trigger: 'axis',
    axisPointer: { type: 'shadow' },
    appendToBody: true,
    backgroundColor: bg2,
    borderColor: rule,
    textStyle: { color: ink }
  };

  // ---------- 图1：AIOps 单次诊断 LLM 调用次数对比 ----------
  var chartLLM = document.getElementById('chart-llm-calls');
  if (chartLLM) {
    var c1 = echarts.init(chartLLM, null, { renderer: 'svg' });
    c1.setOption({
      animation: false,
      color: [accent, accent2],
      legend: {
        data: ['当前架构', '优化后架构'],
        top: 0,
        textStyle: { color: muted }
      },
      grid: { left: '3%', right: '4%', bottom: '3%', top: 40, containLabel: true },
      tooltip: baseTooltip,
      xAxis: {
        type: 'category',
        data: ['Planner\n规划', 'Executor\n执行(5步)', 'Replanner\n评估', 'ResponseGen\n报告生成', '合计'],
        axisLine: { lineStyle: { color: rule } },
        axisLabel: { color: muted, fontSize: 11, lineHeight: 14 }
      },
      yAxis: {
        type: 'value',
        name: 'LLM 调用次数',
        nameTextStyle: { color: muted },
        axisLine: { lineStyle: { color: rule } },
        axisLabel: { color: muted },
        splitLine: { lineStyle: { color: rule, type: 'dashed' } }
      },
      series: [
        {
          name: '当前架构',
          type: 'bar',
          data: [1, 10, 5, 1, 17],
          label: { show: true, position: 'top', color: ink, fontWeight: 600 },
          barGap: '10%'
        },
        {
          name: '优化后架构',
          type: 'bar',
          data: [1, 5, 3, 1, 10],
          label: { show: true, position: 'top', color: ink, fontWeight: 600 }
        }
      ]
    });
    window.addEventListener('resize', function () { c1.resize(); });
  }

  // ---------- 图2：五维痛点严重度评估 ----------
  var chartRadar = document.getElementById('chart-pain-radar');
  if (chartRadar) {
    var c2 = echarts.init(chartRadar, null, { renderer: 'svg' });
    c2.setOption({
      animation: false,
      color: [accent],
      tooltip: { appendToBody: true, backgroundColor: bg2, borderColor: rule, textStyle: { color: ink } },
      radar: {
        indicator: [
          { name: '智能核心层', max: 10 },
          { name: '工具调用链路', max: 10 },
          { name: '产品交互层', max: 10 },
          { name: '工程落地与成本', max: 10 },
          { name: '业务商业化', max: 10 }
        ],
        center: ['50%', '54%'],
        radius: '62%',
        axisName: { color: ink, fontSize: 12 },
        splitLine: { lineStyle: { color: rule } },
        splitArea: { areaStyle: { color: [bg2, 'transparent'] } },
        axisLine: { lineStyle: { color: rule } }
      },
      series: [
        {
          type: 'radar',
          data: [
            {
              value: [7.5, 8.5, 7, 8, 9],
              name: '当前痛点严重度',
              areaStyle: { color: accent + '33' },
              lineStyle: { color: accent, width: 2 },
              itemStyle: { color: accent }
            }
          ]
        }
      ]
    });
    window.addEventListener('resize', function () { c2.resize(); });
  }

  // ---------- 图3：优化收益对比（单次诊断耗时与成本） ----------
  var chartBenefit = document.getElementById('chart-benefit');
  if (chartBenefit) {
    var c3 = echarts.init(chartBenefit, null, { renderer: 'svg' });
    c3.setOption({
      animation: false,
      color: [accent, accent2],
      legend: {
        data: ['当前', '优化后'],
        top: 0,
        textStyle: { color: muted }
      },
      grid: { left: '3%', right: '4%', bottom: '3%', top: 40, containLabel: true },
      tooltip: baseTooltip,
      xAxis: {
        type: 'category',
        data: ['诊断端到端耗时(秒)', 'LLM调用次数', 'Token消耗(估算·千)', '工具重复拉取次数'],
        axisLine: { lineStyle: { color: rule } },
        axisLabel: { color: muted, fontSize: 11, lineHeight: 14, interval: 0 }
      },
      yAxis: {
        type: 'value',
        axisLine: { lineStyle: { color: rule } },
        axisLabel: { color: muted },
        splitLine: { lineStyle: { color: rule, type: 'dashed' } }
      },
      series: [
        {
          name: '当前',
          type: 'bar',
          data: [150, 17, 48, 15],
          label: { show: true, position: 'top', color: ink, fontWeight: 600 }
        },
        {
          name: '优化后',
          type: 'bar',
          data: [70, 10, 26, 2],
          label: { show: true, position: 'top', color: ink, fontWeight: 600 }
        }
      ]
    });
    window.addEventListener('resize', function () { c3.resize(); });
  }
})();
