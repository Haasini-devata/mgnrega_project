from flask import Flask, render_template, jsonify, request
import requests
import sqlite3
import os
import threading
import time
import json

app = Flask(__name__)

DB_PATH = 'db/msme.db'
CACHE_PATH = 'data_cache/msme.json'
API_URL = 'https://api.data.gov.in/resource/8b68ae56-84cf-4728-a0a6-1be11028dea7?api-key=579b464db66ec23bdd000001cdd3946e44ce4aad7209ff7b23ac571b&format=json'


def ensure_db():
    os.makedirs('db', exist_ok=True)
    with sqlite3.connect(DB_PATH) as conn:
        c = conn.cursor()
        c.execute('''
            CREATE TABLE IF NOT EXISTS msme_units (
                state TEXT,
                district TEXT,
                enterprise_name TEXT,
                registration_date TEXT,
                pincode TEXT,
                activities TEXT,
                address TEXT,
                UNIQUE (enterprise_name, registration_date, district)
            );
        ''')
        conn.commit()

def fetch_and_cache():
    while True:
        try:
            print('Fetching MSME data...')
            resp = requests.get(API_URL)
            data = resp.json()
            print("API RESPONSE:", json.dumps(data, indent=2)[:2000], "...\n")  # Preview only first 2000 chars
            os.makedirs('data_cache', exist_ok=True)
            with open(CACHE_PATH, 'w') as f:
                json.dump(data, f)
            with sqlite3.connect(DB_PATH) as conn:
                c = conn.cursor()
                count = 0
                for rec in data.get('records', []):
                    state = rec.get('State', '')
                    district = rec.get('District', '')
                    enterprise_name = rec.get('EnterpriseName', '')
                    registration_date = rec.get('RegistrationDate', '')
                    pincode = rec.get('Pincode', '')
                    activities = rec.get('Activities', '')
                    address = rec.get('CommunicationAddress', '')
                    c.execute(
                        '''INSERT OR REPLACE INTO msme_units
                        (state, district, enterprise_name, registration_date, pincode, activities, address)
                        VALUES (?, ?, ?, ?, ?, ?, ?)''',
                        (state, district, enterprise_name, registration_date, pincode, activities, address)
                    )
                    count += 1
                conn.commit()
            print(f'Cached {count} MSME units.')
        except Exception as e:
            print('Data fetch/store failed:', e)
        time.sleep(60*60*24) 

ensure_db()
threading.Thread(target=fetch_and_cache, daemon=True).start()

@app.route('/')
def home():
    return render_template('index.html')

@app.route('/api/states')
def api_states():
    with sqlite3.connect(DB_PATH) as conn:
        c = conn.cursor()
        c.execute('SELECT DISTINCT state FROM msme_units ORDER BY state ASC')
        states = [row[0] for row in c.fetchall()]
    return jsonify({'states': states})

@app.route('/api/districts')
def api_districts():
    state = request.args.get('state', '')
    with sqlite3.connect(DB_PATH) as conn:
        c = conn.cursor()
        if state:
            c.execute('SELECT DISTINCT district FROM msme_units WHERE state=? ORDER BY district ASC', (state,))
        else:
            c.execute('SELECT DISTINCT district FROM msme_units ORDER BY district ASC')
        districts = [row[0] for row in c.fetchall()]
    return jsonify({'districts': districts})

@app.route('/api/units')
def api_units():
    state = request.args.get('state', '')
    district = request.args.get('district', '')
    with sqlite3.connect(DB_PATH) as conn:
        c = conn.cursor()
        query = 'SELECT enterprise_name, registration_date, pincode, activities, address FROM msme_units WHERE 1=1'
        params = []
        if state:
            query += ' AND state=?'
            params.append(state)
        if district:
            query += ' AND district=?'
            params.append(district)
        c.execute(query, params)
        results = [
            {
                'enterprise_name': row[0],
                'registration_date': row[1],
                'pincode': row[2],
                'activities': row[3],
                'address': row[4]
            } for row in c.fetchall()
        ]
    return jsonify({'units': results})

if __name__ == "__main__":
    app.run(debug=True, host="0.0.0.0", port=5000)
