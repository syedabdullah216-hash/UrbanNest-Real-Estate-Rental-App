# Is file ko apni website ke folder mein rakh kar chalayein:  python get_photos.py
# Ye saari photos (Pexels, free licence) "images" folder mein sahi naam se download kar deta hai.
import os, urllib.request
PHOTOS = {
    'house-1.jpg': '164558/pexels-photo-164558.jpeg',
    'house-2.jpg': '209296/pexels-photo-209296.jpeg',
    'house-3.jpg': '1396132/pexels-photo-1396132.jpeg',
    'house-4.jpg': '209315/pexels-photo-209315.jpeg',
    'portion-1.jpg': '3555615/pexels-photo-3555615.jpeg',
    'portion-2.jpg': '106399/pexels-photo-106399.jpeg',
    'portion-3.jpg': '10625963/pexels-photo-10625963.jpeg',
    'portion-4.jpg': '5524165/pexels-photo-5524165.jpeg',
    'flat-1.jpg': '19963723/pexels-photo-19963723/free-photo-of-apartment-building-and-clear-sky.jpeg',
    'flat-2.jpg': '20852247/pexels-photo-20852247/free-photo-of-exterior-of-an-apartment-building.jpeg',
    'flat-3.jpg': '34135423/pexels-photo-34135423/free-photo-of-modern-apartment-building-at-sunset.jpeg',
    'flat-4.jpg': '26902734/pexels-photo-26902734/free-photo-of-exterior-of-a-building.jpeg',
    'flat-5.jpg': '13458422/pexels-photo-13458422.jpeg',
    'flat-6.jpg': '6421786/pexels-photo-6421786.jpeg',
    'room-1.jpg': '35018315/pexels-photo-35018315/free-photo-of-spacious-modern-bedroom-with-minimalist-design.jpeg',
    'room-2.jpg': '15096879/pexels-photo-15096879/free-photo-of-living-room-interior-design.jpeg',
    'room-3.jpg': '6508341/pexels-photo-6508341.jpeg',
    'room-4.jpg': '35824886/pexels-photo-35824886/free-photo-of-modern-cozy-bedroom-interior-with-subtle-lighting.jpeg',
}
os.makedirs('images', exist_ok=True)
for name, u in PHOTOS.items():
    url = 'https://images.pexels.com/photos/' + u + '?auto=compress&cs=tinysrgb&w=700'
    try:
        req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
        open('images/' + name, 'wb').write(urllib.request.urlopen(req, timeout=30).read())
        print('ok  ', name)
    except Exception as e:
        print('FAIL', name, e)
print('Done. Ab "images" folder ko website ke saath GitHub par upload karein.')
