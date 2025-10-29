# setup_mgnrega.ps1
# Creates folders, writes source code, installs dependencies, starts Flask

Write-Host "Creating directories..."
mkdir db -Force
mkdir data_cache -Force
mkdir static -Force
mkdir static\css -Force
mkdir static\js -Force
mkdir templates -Force

Write-Host "Creating requirements.txt..."
@"
Flask==3.0.0
requests
"@ | Out-File requirements.txt -Encoding utf8

Write-Host "Creating static\css\custom.css..."
@"
body {
  background: #f7fafc;
}
.card {
  border-color: #007bff;
}
"@ | Out-File static\css\custom.css -Encoding utf8

Write-Host "Creating static\js\main.js..."
@"
document.addEventListener('DOMContentLoaded', function() {
  fetch('/api/districts')
    .then(resp => resp.json())
    .then(data => {
      let sel = document.getElementById('districtSelector');
      data.districts.forEach(d => {
        let opt = document.createElement('option');
        opt.value = d; opt.innerText = d;
        sel.appendChild(opt);
      });
      sel.onchange = () => loadDistrict(sel.value);
      if(sel.options.length > 0) sel.onchange();
    });

  let chart = null;
  window.loadDistrict = function(district) {
    fetch('/api/performance?district=' + encodeURIComponent(district))
      .then(resp => resp.json())
      .then(data => {
        document.getElementById('chartBox').style.display = 'block';
        document.getElementById('cardTitle').innerText = district + ' – Households Employed';
        drawChart(data.months, data.households);
      });
  };

  function drawChart(months, values) {
    let ctx = document.getElementById('performanceChart').getContext('2d');
    if(chart) chart.destroy();
    chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: months,
        datasets: [{
          label: 'Households Provided MGNREGA Work',
          data: values,
          backgroundColor: 'rgba(0,123,255,0.2)',
          borderColor: 'rgba(0,123,255,1)',
          borderWidth: 2,
          fill: true
        }]
      },
      options: {
        scales: {
          y: { beginAtZero: true }
        }
      }
    });
  }
});
"@ | Out-File static\js\main.js -Encoding utf8

Write-Host "Creating templates\index.html..."
@"
<!DOCTYPE html>
<html lang='en'>
<head>
  <meta charset='UTF-8'>
  <title>Our Voice, Our Rights – MGNREGA Dashboard</title>
  <meta name='viewport' content='width=device-width, initial-scale=1'>
  <link rel='stylesheet' href='https://maxcdn.bootstrapcdn.com/bootstrap/4.1.3/css/bootstrap.min.css'>
  <link rel='stylesheet' href='{{ url_for('static', filename='css/custom.css') }}'>
</head>
<body>
<div class='container'>
  <h1 class='my-4 text-center'>Our Voice, Our Rights</h1>
  <p class='lead'>See how your district is performing in the MGNREGA program<br>
    Select your district below.</p>
  <div class='form-group'>
    <label for='districtSelector'><strong>Choose District:</strong></label>
    <select class='form-control' id='districtSelector'></select>
  </div>
  <div id='chartBox' class='card mt-4' style='display:none;'>
    <div class='card-body'>
      <h4 id='cardTitle'></h4>
      <canvas id='performanceChart'></canvas>
    </div>
  </div>
</div>
<script src='https://cdn.jsdelivr.net/npm/chart.js'></script>
<script src='{{ url_for('static', filename='js/main.js') }}'></script>
</body>
</html>
"@ | Out-File templates\index.html -Encoding utf8

Write-Host "Creating app.py..."
@"
from flask import Flask, render_template, jsonify, request
import requests
import sqlite3
import os
import threading
import time
import json

app = Flask(__name__)

DB_PATH = 'db/mgnrega.db'
CACHE_PATH = 'data_cache/mgnrega.json'
API_URL = 'https://your-government-api-url/data'  # Replace with real API endpoint
STATE_NAME = 'Uttar Pradesh'  # Example large state

def ensure_db():
    os.makedirs('db', exist_ok=True)
    with sqlite3.connect(DB_PATH) as conn:
        c = conn.cursor()
        c.execute('''
            CREATE TABLE IF NOT EXISTS performance (
                district TEXT,
                month TEXT,
                households INTEGER,
                UNIQUE(district, month)
            );
        ''')
        conn.commit()

def fetch_and_cache():
    while True:
        try:
            print('Fetching MGNREGA data...')
            resp = requests.get(API_URL)
            data = resp.json()
            os.makedirs('data_cache', exist_ok=True)
            with open(CACHE_PATH, 'w') as f:
                json.dump(data, f)
            with sqlite3.connect(DB_PATH) as conn:
                c = conn.cursor()
                for rec in data['records']:
                    c.execute('''
                        INSERT OR REPLACE INTO performance (district, month, households)
                        VALUES (?, ?, ?)
                    ''', (rec['district'], rec['month'], int(rec['households'])))
                conn.commit()
            print('MGNREGA data updated.')
        except Exception as e:
            print('Data fetch/store failed:', e)
        time.sleep(60 * 60 * 24)  # Update every 24 hours

@app.before_first_request
def startup():
    ensure_db()
    thread = threading.Thread(target=fetch_and_cache, daemon=True)
    thread.start()

@app.route('/')
def home():
    return render_template('index.html')

@app.route('/api/districts')
def api_districts():
    with sqlite3.connect(DB_PATH) as conn:
        c = conn.cursor()
        c.execute('SELECT DISTINCT district FROM performance ORDER BY district ASC')
        districts = [row[0] for row in c.fetchall()]
    return jsonify({'districts': districts})

@app.route('/api/performance')
def api_performance():
    district = request.args.get('district')
    with sqlite3.connect(DB_PATH) as conn:
        c = conn.cursor()
        c.execute('''
            SELECT month, households FROM performance
            WHERE district = ?
            ORDER BY month ASC
        ''', (district,))
        data = c.fetchall()
    return jsonify({
        'months': [row[0] for row in data],
        'households': [row[1] for row in data]
    })

if __name__ == "__main__":
    ensure_db()
    app.run(debug=True, host="0.0.0.0", port=5000)
"@ | Out-File app.py -Encoding utf8

Write-Host "Installing Python dependencies..."
pip install -r requirements.txt

Write-Host "Launching your Flask app. Press Ctrl+C to stop."
python app.py
