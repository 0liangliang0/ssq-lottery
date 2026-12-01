#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
双色球历史数据抓取与合并脚本
- 从中彩网 (zhcw.com) 抓取 2003 年至今全部历史开奖数据
- 从福彩官方 API (cwl.gov.cn) 获取 2013 年至今的权威数据（含奖级、奖金详情）
- 合并两份数据，以官方 API 数据为准，生成完整 JSON 数据集
"""
import json
import re
import time
import os
import sys
from datetime import datetime

try:
    import requests
    from bs4 import BeautifulSoup
    import urllib3
    urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)
except ImportError:
    print("请先安装依赖: pip3 install requests beautifulsoup4")
    sys.exit(1)

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(BASE_DIR, "data")
os.makedirs(DATA_DIR, exist_ok=True)

HEADERS = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
                  "(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
}

ZHCW_LIST_URL = "http://kaijiang.zhcw.com/zhcw/html/ssq/list_{}.html"
CWL_API_URL = "https://www.cwl.gov.cn/cwl_admin/front/cwlkj/search/kjxx/findDrawNotice"


def parse_issue(issue_str):
    """标准化期号：'03001' -> '2003001', '2003001' -> '2003001'"""
    s = str(issue_str).strip()
    if len(s) == 5 and s.isdigit():
        return "20" + s
    return s


def fetch_zhcw():
    """从中彩网抓取全部历史数据"""
    print("=" * 60)
    print("开始从中彩网抓取历史数据...")
    all_records = {}
    session = requests.Session()
    session.headers.update(HEADERS)

    # 第 1 页获取总页数
    resp = session.get(ZHCW_LIST_URL.format(1), timeout=20)
    resp.encoding = "utf-8"
    soup = BeautifulSoup(resp.text, "html.parser")
    text = soup.get_text(" ", strip=True)
    m = re.search(r"共\s*(\d+)\s*页", text)
    total_pages = int(m.group(1)) if m else 177
    print(f"共 {total_pages} 页待抓取")

    for page in range(1, total_pages + 1):
        try:
            if page > 1:
                resp = session.get(ZHCW_LIST_URL.format(page), timeout=20)
                resp.encoding = "utf-8"
            soup = BeautifulSoup(resp.text, "html.parser")
            table = soup.find("table")
            if not table:
                print(f"  第 {page} 页无表格，跳过")
                continue
            rows = table.find_all("tr")
            for row in rows:
                cells = [c.get_text(strip=True) for c in row.find_all("td")]
                if len(cells) < 4:
                    continue
                date = cells[0]
                issue = parse_issue(cells[1])
                nums = cells[2]
                if not re.match(r"^\d{14}$", nums):
                    continue
                red = [nums[i:i+2] for i in range(0, 12, 2)]
                blue = nums[12:14]
                # 校验号码范围
                if not all(1 <= int(x) <= 33 for x in red) or not (1 <= int(blue) <= 16):
                    continue
                record = {
                    "code": issue,
                    "date": date,
                    "red": red,
                    "blue": blue,
                    "source": "zhcw",
                }
                all_records[issue] = record
            if page % 20 == 0 or page == total_pages:
                print(f"  已抓取 {page}/{total_pages} 页，累计 {len(all_records)} 期")
            time.sleep(0.15)
        except Exception as e:
            print(f"  第 {page} 页抓取失败: {e}")
            continue

    print(f"中彩网抓取完成，共 {len(all_records)} 期")
    return all_records


def fetch_cwl():
    """从福彩官方 API 获取权威数据（含奖级奖金）"""
    print("=" * 60)
    print("开始从福彩官方 API 获取权威数据...")
    params = {
        "name": "ssq",
        "issueCount": 5000,
    }
    headers = dict(HEADERS)
    headers["Referer"] = "https://www.cwl.gov.cn/"
    resp = requests.get(CWL_API_URL, params=params, headers=headers, timeout=40, verify=False)
    data = resp.json()
    if data.get("state") != 0:
        print(f"官方 API 返回错误: {data.get('message')}")
        return {}
    result = data.get("result", [])
    records = {}
    for item in result:
        issue = str(item.get("code", ""))
        if not issue:
            continue
        date_raw = item.get("date", "")
        date = re.sub(r"\([^)]*\)", "", date_raw).strip()
        red = item.get("red", "").split(",")
        blue = item.get("blue", "")
        prizegrades = []
        for pg in item.get("prizegrades", []):
            prizegrades.append({
                "type": pg.get("type"),
                "num": pg.get("typenum", ""),
                "money": pg.get("typemoney", ""),
            })
        records[issue] = {
            "code": issue,
            "date": date,
            "red": [x.strip() for x in red],
            "blue": blue.strip(),
            "sales": item.get("sales", ""),
            "poolmoney": item.get("poolmoney", ""),
            "prizegrades": prizegrades,
            "source": "cwl",
        }
    print(f"官方 API 获取完成，共 {len(records)} 期")
    return records


def merge_data(zhcw_data, cwl_data):
    """合并数据：官方 API 优先，中彩网补充早期数据"""
    print("=" * 60)
    print("合并数据...")
    merged = dict(zhcw_data)
    for issue, record in cwl_data.items():
        # 官方数据覆盖或补充
        merged[issue] = record
    # 按期号排序（升序）
    sorted_records = sorted(merged.values(), key=lambda r: r["code"])
    print(f"合并后共 {len(sorted_records)} 期")
    if sorted_records:
        print(f"最早: {sorted_records[0]['code']} ({sorted_records[0]['date']})")
        print(f"最新: {sorted_records[-1]['code']} ({sorted_records[-1]['date']})")
    return sorted_records


def save_data(records):
    """保存 JSON 数据集"""
    output = {
        "meta": {
            "name": "双色球历史开奖数据",
            "total": len(records),
            "updated_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
            "sources": ["中彩网 (2003-2012)", "中国福彩网官方 API (2013至今)"],
        },
        "data": records,
    }
    # 完整数据
    full_path = os.path.join(DATA_DIR, "ssq_history.json")
    with open(full_path, "w", encoding="utf-8") as f:
        json.dump(output, f, ensure_ascii=False, separators=(",", ":"))
    print(f"完整数据已保存: {full_path} ({os.path.getsize(full_path)} 字节)")

    # 精简版（供前端使用，去掉冗余字段）
    slim_data = []
    for r in records:
        item = {
            "code": r["code"],
            "date": r["date"],
            "red": r["red"],
            "blue": r["blue"],
        }
        if "prizegrades" in r:
            item["prizegrades"] = r["prizegrades"]
        slim_data.append(item)
    slim_output = {
        "meta": output["meta"],
        "data": slim_data,
    }
    slim_path = os.path.join(DATA_DIR, "ssq_history_slim.json")
    with open(slim_path, "w", encoding="utf-8") as f:
        json.dump(slim_output, f, ensure_ascii=False, separators=(",", ":"))
    print(f"精简数据已保存: {slim_path} ({os.path.getsize(slim_path)} 字节)")
    return full_path, slim_path


def main():
    zhcw_data = fetch_zhcw()
    cwl_data = fetch_cwl()
    merged = merge_data(zhcw_data, cwl_data)
    if not merged:
        print("错误：未获取到任何数据")
        sys.exit(1)
    save_data(merged)


if __name__ == "__main__":
    main()
