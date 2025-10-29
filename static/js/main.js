document.addEventListener('DOMContentLoaded', function() {
  const stateSel = document.getElementById('stateSelector');
  const districtSel = document.getElementById('districtSelector');
  const unitsCard = document.getElementById('unitsCard');
  const unitsTitle = document.getElementById('unitsTitle');
  const unitsTable = document.getElementById('unitsTable').getElementsByTagName('tbody')[0];

 
  fetch('/api/states')
    .then(resp => resp.json())
    .then(data => {
      stateSel.innerHTML = '<option value="">Select State</option>';
      data.states.forEach(st => {
        const opt = document.createElement('option');
        opt.value = st;
        opt.innerText = st;
        stateSel.appendChild(opt);
      });
    });

  stateSel.onchange = function() {
    const state = stateSel.value;
    if (!state) {
      districtSel.innerHTML = '<option value="">Select District</option>';
      return;
    }
    fetch('/api/districts?state=' + encodeURIComponent(state))
      .then(resp => resp.json())
      .then(data => {
        districtSel.innerHTML = '<option value="">Select District</option>';
        data.districts.forEach(dist => {
          const opt = document.createElement('option');
          opt.value = dist;
          opt.innerText = dist;
          districtSel.appendChild(opt);
        });
      });
  };

  
  districtSel.onchange = function() {
    const state = stateSel.value;
    const district = districtSel.value;
    if (!state || !district) {
      unitsCard.style.display = 'none';
      return;
    }
    fetch(`/api/units?state=${encodeURIComponent(state)}&district=${encodeURIComponent(district)}`)
      .then(resp => resp.json())
      .then(data => {
      
        unitsCard.style.display = 'block';
        unitsTitle.innerText = `MSME Units in ${district}, ${state}`;
  
        unitsTable.innerHTML = '';
        if (data.units.length === 0) {
          unitsTable.innerHTML = '<tr><td colspan="5" class="text-center">No MSME units found.</td></tr>';
          return;
        }
      
        data.units.forEach(unit => {
          const tr = document.createElement('tr');
          tr.innerHTML = `
            <td>${unit.enterprise_name}</td>
            <td>${unit.registration_date}</td>
            <td>${unit.pincode}</td>
            <td>${unit.activities}</td>
            <td>${unit.address}</td>
          `;
          unitsTable.appendChild(tr);
        });
      });
  };
});
